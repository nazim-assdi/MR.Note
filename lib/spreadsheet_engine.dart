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
    final ranges = RegExp(r'\b(SUM|AVERAGE|MIN|MAX|COUNT)\(([A-Z]{1,3}[1-9][0-9]*):([A-Z]{1,3}[1-9][0-9]*)\)');
    expression = expression.replaceAllMapped(ranges, (match) {
      final values = _range(match.group(2)!, match.group(3)!, stack);
      final numbers = values.where((value) => value != null).cast<double>().toList();
      final fn = match.group(1)!;
      if (fn == 'COUNT') {
        return numbers.length.toString();
      }
      if (numbers.isEmpty) {
        return '0';
      }
      final result = switch (fn) {
        'SUM' => numbers.fold<double>(0, (sum, value) => sum + value),
        'AVERAGE' => numbers.reduce((a, b) => a + b) / numbers.length,
        'MIN' => numbers.reduce((a, b) => a < b ? a : b),
        'MAX' => numbers.reduce((a, b) => a > b ? a : b),
        _ => 0.0,
      };
      return result.toString();
    });
    final references = RegExp(r'\b[A-Z]{1,3}[1-9][0-9]*\b');
    expression = expression.replaceAllMapped(references, (match) => _cell(match.group(0)!, stack).toString());
    return CalculatorEngine(expression).calculate();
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
