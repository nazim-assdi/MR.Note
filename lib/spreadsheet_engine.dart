import 'calculator_engine.dart';

class SpreadsheetEngine {
  SpreadsheetEngine(this.cells);

  final Map<String, String> cells;

  String display(String address) {
    final raw = cells[address.toUpperCase()] ?? '';
    if (raw.trim().isEmpty) {
      return '';
    }
    if (!raw.trim().startsWith('=')) {
      return raw;
    }
    try {
      return format(evaluate(address));
    } catch (_) {
      return '#ERROR';
    }
  }

  double evaluate(String address) => _cell(address.toUpperCase(), <String>{});

  double _cell(String address, Set<String> stack) {
    if (!RegExp(r'^[A-Z]{1,3}[1-9][0-9]*$').hasMatch(address)) {
      throw const FormatException('Invalid cell reference');
    }
    final raw = (cells[address] ?? '').trim();
    if (raw.isEmpty) {
      return 0;
    }
    if (!raw.startsWith('=')) {
      final number = double.tryParse(raw.replaceAll(',', ''));
      return number ?? 0;
    }
    if (!stack.add(address)) {
      throw const FormatException('Circular reference');
    }
    try {
      return _formula(raw.substring(1), stack);
    } finally {
      stack.remove(address);
    }
  }

  double _formula(String source, Set<String> stack) {
    var expression = source.toUpperCase();

    final sumIf = RegExp(
      r'\bSUMIF\(([A-Z]{1,3}[1-9][0-9]*):([A-Z]{1,3}[1-9][0-9]*),\s*("[^"]*"|[^,)]+)(?:,\s*([A-Z]{1,3}[1-9][0-9]*:[A-Z]{1,3}[1-9][0-9]*))?\)',
    );
    expression = expression.replaceAllMapped(sumIf, (match) {
      final criteriaRange = _rangeEntries(match.group(1)!, match.group(2)!);
      final criteria = match.group(3)!.trim();
      final sumAddresses = match.group(4) == null
          ? null
          : _rangeEntries(
              match.group(4)!.split(':').first,
              match.group(4)!.split(':').last,
            );
      var total = 0.0;
      for (var index = 0; index < criteriaRange.length; index++) {
        final entry = criteriaRange[index];
        if (!_matchesCriterion(entry.$2, criteria)) continue;
        final raw = sumAddresses == null
            ? entry.$2
            : index < sumAddresses.length
                ? sumAddresses[index].$2
                : '';
        final number = _numericValue(raw);
        if (number != null) total += number;
      }
      return total.toString();
    });

    final countedRanges = RegExp(
      r'\b(COUNTA|COUNTBLANK|COUNTIF)\(([A-Z]{1,3}[1-9][0-9]*):([A-Z]{1,3}[1-9][0-9]*)(?:,\s*("[^"]*"|[^,)]+))?\)',
    );
    expression = expression.replaceAllMapped(countedRanges, (match) {
      final entries = _rangeEntries(match.group(2)!, match.group(3)!);
      final function = match.group(1)!;
      final count = switch (function) {
        'COUNTA' => entries.where((entry) => entry.$2.trim().isNotEmpty).length,
        'COUNTBLANK' => entries.where((entry) => entry.$2.trim().isEmpty).length,
        'COUNTIF' => entries.where(
            (entry) => _matchesCriterion(entry.$2, match.group(4) ?? ''),
          ).length,
        _ => 0,
      };
      return count.toString();
    });

    final ifFunction = RegExp(
      r'\bIF\(([^,]+)(>=|<=|<>|=|>|<)([^,]+),\s*([^,]+),\s*([^)]+)\)',
    );
    expression = expression.replaceAllMapped(ifFunction, (match) {
      final left = _numericOperand(match.group(1)!, stack);
      final right = _numericOperand(match.group(3)!, stack);
      final result = switch (match.group(2)) {
        '>' => left > right,
        '<' => left < right,
        '>=' => left >= right,
        '<=' => left <= right,
        '<>' => left != right,
        '=' => left == right,
        _ => false,
      };
      return (result ? match.group(4)! : match.group(5)!).trim();
    });

    final ranges = RegExp(r'\b(SUM|AVERAGE|MIN|MAX|COUNT|PRODUCT|MEDIAN)\(([A-Z]{1,3}[1-9][0-9]*):([A-Z]{1,3}[1-9][0-9]*)\)');
    expression = expression.replaceAllMapped(ranges, (match) {
      final values = _range(match.group(2)!, match.group(3)!, stack);
      final numbers = values.where((value) => value != null).cast<double>().toList();
      final fn = match.group(1)!;
      if (fn == 'COUNT') {
        return numbers.length.toString();
      }
      if (fn == 'PRODUCT') {
        return numbers.fold<double>(1, (product, value) => product * value).toString();
      }
      if (numbers.isEmpty) {
        return '0';
      }
      final result = switch (fn) {
        'SUM' => numbers.fold<double>(0, (sum, value) => sum + value),
        'AVERAGE' => numbers.reduce((a, b) => a + b) / numbers.length,
        'MIN' => numbers.reduce((a, b) => a < b ? a : b),
        'MAX' => numbers.reduce((a, b) => a > b ? a : b),
        'MEDIAN' => _median(numbers),
        _ => 0.0,
      };
      return result.toString();
    });
    final references = RegExp(r'\b[A-Z]{1,3}[1-9][0-9]*\b');
    expression = expression.replaceAllMapped(references, (match) => _cell(match.group(0)!, stack).toString());

    expression = expression.replaceAllMapped(
      RegExp(r'\b(ABS|SQRT)\((-?(?:\d+(?:\.\d*)?|\.\d+))\)'),
      (match) {
        final value = double.parse(match.group(2)!);
        return (match.group(1) == 'ABS' ? value.abs() : _sqrt(value)).toString();
      },
    );
    expression = expression.replaceAllMapped(
      RegExp(r'\bROUND\((-?(?:\d+(?:\.\d*)?|\.\d+)),\s*(-?\d+)\)'),
      (match) {
        final value = double.parse(match.group(1)!);
        final digits = int.parse(match.group(2)!).clamp(0, 10).toInt();
        final factor = _pow10(digits);
        return ((value * factor).roundToDouble() / factor).toString();
      },
    );
    expression = expression.replaceAllMapped(
      RegExp(r'\bPOWER\((-?(?:\d+(?:\.\d*)?|\.\d+)),\s*(-?(?:\d+(?:\.\d*)?|\.\d+))\)'),
      (match) => _power(
        double.parse(match.group(1)!),
        double.parse(match.group(2)!),
      ).toString(),
    );
    return CalculatorEngine(expression).calculate();
  }

  double _median(List<double> values) {
    final sorted = List<double>.from(values)..sort();
    final middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) {
      return sorted[middle];
    }
    return (sorted[middle - 1] + sorted[middle]) / 2;
  }

  double _pow10(int digits) {
    var result = 1.0;
    for (var index = 0; index < digits; index++) {
      result *= 10;
    }
    return result;
  }

  double _sqrt(double value) {
    if (value < 0) {
      throw const FormatException('SQRT requires a non-negative value');
    }
    if (value == 0) {
      return 0;
    }
    var estimate = value >= 1 ? value : 1.0;
    for (var index = 0; index < 40; index++) {
      estimate = (estimate + value / estimate) / 2;
    }
    return estimate;
  }

  double _power(double base, double exponent) {
    final value = base.toDouble() == 0 && exponent < 0
        ? double.infinity
        : _integerPower(base, exponent);
    if (!value.isFinite) {
      throw const FormatException('Invalid POWER result');
    }
    return value;
  }

  double _integerPower(double base, double exponent) {
    if (exponent == exponent.truncateToDouble() &&
        exponent.abs() <= 1000) {
      var result = 1.0;
      var factor = base;
      var power = exponent.abs().toInt();
      while (power > 0) {
        if (power.isOdd) result *= factor;
        factor *= factor;
        power >>= 1;
      }
      return exponent < 0 ? 1 / result : result;
    }
    if (base < 0) {
      throw const FormatException('Invalid POWER arguments');
    }
    return _exp(exponent * _ln(base));
  }

  double _ln(double value) {
    if (value <= 0) {
      throw const FormatException('Invalid logarithm');
    }
    var x = value;
    var shifts = 0;
    while (x > 1.5) {
      x /= 2;
      shifts++;
    }
    while (x < 0.75) {
      x *= 2;
      shifts--;
    }
    final z = (x - 1) / (x + 1);
    final z2 = z * z;
    var term = z;
    var sum = 0.0;
    for (var n = 1; n <= 99; n += 2) {
      sum += term / n;
      term *= z2;
    }
    return 2 * sum + shifts * 0.6931471805599453;
  }

  double _exp(double value) {
    var term = 1.0;
    var sum = 1.0;
    for (var n = 1; n <= 80; n++) {
      term *= value / n;
      sum += term;
      if (term.abs() < 1e-14) {
        break;
      }
    }
    return sum;
  }

  double _numericOperand(String raw, Set<String> stack) {
    final token = raw.trim();
    if (RegExp(r'^[A-Z]{1,3}[1-9][0-9]*
    final a = _coordinates(start);
    final b = _coordinates(end);
    final minCol = a.$1 < b.$1 ? a.$1 : b.$1;
    final maxCol = a.$1 > b.$1 ? a.$1 : b.$1;
    final minRow = a.$2 < b.$2 ? a.$2 : b.$2;
    final maxRow = a.$2 > b.$2 ? a.$2 : b.$2;
    if ((maxCol - minCol + 1) * (maxRow - minRow + 1) > 1000) {
      throw const FormatException('Range is too large');
    }
    final result = <double?>[];
    for (var row = minRow; row <= maxRow; row++) {
      for (var col = minCol; col <= maxCol; col++) {
        final address = '${_columnName(col)}$row';
        final raw = (cells[address] ?? '').trim();
        if (raw.isEmpty) {
          continue;
        }
        if (!raw.startsWith('=') && double.tryParse(raw.replaceAll(',', '')) == null) {
          continue;
        }
        result.add(_cell(address, stack));
      }
    }
    return result;
  }

  (int, int) _coordinates(String address) {
    final match = RegExp(r'^([A-Z]+)([0-9]+)$').firstMatch(address)!;
    var col = 0;
    for (final code in match.group(1)!.codeUnits) {
      col = col * 26 + code - 64;
    }
    return (col, int.parse(match.group(2)!));
  }

  String _columnName(int index) {
    var value = index;
    var result = '';
    while (value > 0) {
      value--;
      result = String.fromCharCode(65 + value % 26) + result;
      value ~/= 26;
    }
    return result;
  }

  static String format(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsPrecision(10).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
).hasMatch(token)) {
      return _cell(token, stack);
    }
    final value = double.tryParse(token.replaceAll(',', ''));
    if (value == null || !value.isFinite) {
      throw const FormatException('Expected a numeric formula argument');
    }
    return value;
  }

  double? _numericValue(String raw) {
    final value = double.tryParse(raw.trim().replaceAll(',', ''));
    return value != null && value.isFinite ? value : null;
  }

  bool _matchesCriterion(String raw, String source) {
    var criterion = source.trim();
    if (criterion.startsWith('"') && criterion.endsWith('"') &&
        criterion.length >= 2) {
      criterion = criterion.substring(1, criterion.length - 1);
    }
    final operatorMatch =
        RegExp(r'^(>=|<=|<>|>|<|=)(.*)
    final a = _coordinates(start);
    final b = _coordinates(end);
    final minCol = a.$1 < b.$1 ? a.$1 : b.$1;
    final maxCol = a.$1 > b.$1 ? a.$1 : b.$1;
    final minRow = a.$2 < b.$2 ? a.$2 : b.$2;
    final maxRow = a.$2 > b.$2 ? a.$2 : b.$2;
    if ((maxCol - minCol + 1) * (maxRow - minRow + 1) > 1000) {
      throw const FormatException('Range is too large');
    }
    final result = <double?>[];
    for (var row = minRow; row <= maxRow; row++) {
      for (var col = minCol; col <= maxCol; col++) {
        final address = '${_columnName(col)}$row';
        final raw = (cells[address] ?? '').trim();
        if (raw.isEmpty) {
          continue;
        }
        if (!raw.startsWith('=') && double.tryParse(raw.replaceAll(',', '')) == null) {
          continue;
        }
        result.add(_cell(address, stack));
      }
    }
    return result;
  }

  (int, int) _coordinates(String address) {
    final match = RegExp(r'^([A-Z]+)([0-9]+)$').firstMatch(address)!;
    var col = 0;
    for (final code in match.group(1)!.codeUnits) {
      col = col * 26 + code - 64;
    }
    return (col, int.parse(match.group(2)!));
  }

  String _columnName(int index) {
    var value = index;
    var result = '';
    while (value > 0) {
      value--;
      result = String.fromCharCode(65 + value % 26) + result;
      value ~/= 26;
    }
    return result;
  }

  static String format(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsPrecision(10).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
).firstMatch(criterion);
    final operator = operatorMatch?.group(1);
    final target = (operatorMatch?.group(2) ?? criterion).trim();
    final actualNumber = _numericValue(raw);
    final targetNumber = _numericValue(target);
    if (operator != null && actualNumber != null && targetNumber != null) {
      return switch (operator) {
        '>' => actualNumber > targetNumber,
        '<' => actualNumber < targetNumber,
        '>=' => actualNumber >= targetNumber,
        '<=' => actualNumber <= targetNumber,
        '<>' => actualNumber != targetNumber,
        '=' => actualNumber == targetNumber,
        _ => false,
      };
    }
    final actual = raw.trim().toUpperCase();
    final expected = target.toUpperCase();
    if (operator == '<>') return actual != expected;
    if (operator == null || operator == '=') return actual == expected;
    return false;
  }

  List<(String, String)> _rangeEntries(String start, String end) {
    final a = _coordinates(start);
    final b = _coordinates(end);
    final minCol = a.$1 < b.$1 ? a.$1 : b.$1;
    final maxCol = a.$1 > b.$1 ? a.$1 : b.$1;
    final minRow = a.$2 < b.$2 ? a.$2 : b.$2;
    final maxRow = a.$2 > b.$2 ? a.$2 : b.$2;
    if ((maxCol - minCol + 1) * (maxRow - minRow + 1) > 1000) {
      throw const FormatException('Range is too large');
    }
    return [
      for (var row = minRow; row <= maxRow; row++)
        for (var column = minCol; column <= maxCol; column++)
          (
            '${_columnName(column)}$row',
            cells['${_columnName(column)}$row'] ?? '',
          ),
    ];
  }

  List<double?> _range(String start, String end, Set<String> stack) {
    final a = _coordinates(start);
    final b = _coordinates(end);
    final minCol = a.$1 < b.$1 ? a.$1 : b.$1;
    final maxCol = a.$1 > b.$1 ? a.$1 : b.$1;
    final minRow = a.$2 < b.$2 ? a.$2 : b.$2;
    final maxRow = a.$2 > b.$2 ? a.$2 : b.$2;
    if ((maxCol - minCol + 1) * (maxRow - minRow + 1) > 1000) {
      throw const FormatException('Range is too large');
    }
    final result = <double?>[];
    for (var row = minRow; row <= maxRow; row++) {
      for (var col = minCol; col <= maxCol; col++) {
        final address = '${_columnName(col)}$row';
        final raw = (cells[address] ?? '').trim();
        if (raw.isEmpty) {
          continue;
        }
        if (!raw.startsWith('=') && double.tryParse(raw.replaceAll(',', '')) == null) {
          continue;
        }
        result.add(_cell(address, stack));
      }
    }
    return result;
  }

  (int, int) _coordinates(String address) {
    final match = RegExp(r'^([A-Z]+)([0-9]+)$').firstMatch(address)!;
    var col = 0;
    for (final code in match.group(1)!.codeUnits) {
      col = col * 26 + code - 64;
    }
    return (col, int.parse(match.group(2)!));
  }

  String _columnName(int index) {
    var value = index;
    var result = '';
    while (value > 0) {
      value--;
      result = String.fromCharCode(65 + value % 26) + result;
      value ~/= 26;
    }
    return result;
  }

  static String format(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsPrecision(10).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
