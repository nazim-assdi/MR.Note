import 'dart:math' as math;

/// A small, safe expression parser used by the calculator and spreadsheet.
class CalculatorEngine {
  CalculatorEngine(this.input);

  final String input;
  int _index = 0;

  double calculate() {
    final value = _expression();
    _spaces();
    if (_index != input.length) {
      throw const FormatException('Unexpected input');
    }
    if (!value.isFinite) {
      throw const FormatException('Result is outside the supported range');
    }
    return value;
  }

  double _expression() {
    var value = _term();
    while (true) {
      _spaces();
      if (_take('+')) {
        value += _term();
      } else if (_take('-') || _take('−')) {
        value -= _term();
      } else {
        return value;
      }
    }
  }

  double _term() {
    var value = _unary();
    while (true) {
      _spaces();
      if (_take('*') || _take('×')) {
        value *= _unary();
      } else if (_take('/') || _take('÷')) {
        final divisor = _unary();
        if (divisor == 0) {
          throw const FormatException('Cannot divide by zero');
        }
        value /= divisor;
      } else if (_take('%')) {
        _spaces();
        final next = _current;
        // A trailing percent is a percentage (12% = 0.12). When a
        // right-hand operand follows, % remains available as modulo.
        if (next == null || ')+-*/÷×,^,'.contains(next)) {
          value /= 100;
        } else {
          final divisor = _unary();
          if (divisor == 0) {
            throw const FormatException('Cannot modulo by zero');
          }
          value %= divisor;
        }
      } else {
        return value;
      }
    }
  }

  double _unary() {
    _spaces();
    if (_take('+')) {\n      return _unary();\n    }
    if (_take('-') || _take('−')) {\n      return -_unary();\n    }
    return _power();
  }

  double _power() {
    final base = _primary();
    _spaces();
    if (_take('^')) {
      return _pow(base, _unary());
    }
    return base;
  }

  double _primary() {
    _spaces();
    if (_take('(')) {
      final value = _expression();
      _spaces();
      if (!_take(')')) {
        throw const FormatException('Missing closing parenthesis');
      }
      return value;
    }

    if (_take('π')) {\n      return math.pi;\n    }

    if (_current != null && _isLetter(_current!)) {
      final start = _index;
      while (_current != null && _isLetter(_current!)) {
        _index++;
      }
      final name = input.substring(start, _index).toLowerCase();
      _spaces();
      if (_take('(')) {
        return _callFunction(name);
      }
      return switch (name) {
        'pi' => math.pi,
        'e' => math.e,
        _ => throw FormatException('Unknown value: $name'),
      };
    }

    final start = _index;
    var hasDigit = false;
    while (_current != null && _isDigit(_current!)) {
      _index++;
      hasDigit = true;
    }
    if (_take('.')) {
      while (_current != null && _isDigit(_current!)) {
        _index++;
        hasDigit = true;
      }
    }
    if (!hasDigit) {
      throw const FormatException('Enter a valid number');
    }
    final value = double.tryParse(input.substring(start, _index));
    if (value == null || !value.isFinite) {
      throw const FormatException('Invalid number');
    }
    return value;
  }

  double _callFunction(String name) {
    final args = <double>[];
    _spaces();
    if (!_take(')')) {
      while (true) {
        args.add(_expression());
        _spaces();
        if (_take(',')) {\n          continue;\n        }
        if (_take(')')) {\n          break;\n        }
        throw const FormatException('Expected , or )');
      }
    }

    double one() {
      if (args.length != 1) {
        throw FormatException('$name requires one value');
      }
      return args[0];
    }

    double firstOfTwo() {
      if (args.length != 2) {
        throw FormatException('$name requires two values');
      }
      return args[0];
    }

    double two() {
      if (args.length != 2) {
        throw FormatException('$name requires two values');
      }
      return args[1];
    }

    final result = switch (name) {
      'abs' => one().abs(),
      'sqrt' => _sqrt(one()),
      'round' => _round(args),
      'floor' => one().floorToDouble(),
      'ceil' => one().ceilToDouble(),
      'sin' => math.sin(one() * math.pi / 180),
      'cos' => math.cos(one() * math.pi / 180),
      'tan' => _tan(one()),
      'ln' => _log(one()),
      'log' => _log10(one()),
      'exp' => math.exp(one()),
      'pow' => _pow(firstOfTwo(), two()),
      'mod' => _mod(firstOfTwo(), two()),
      'min' => _min(args),
      'max' => _max(args),
      'fact' => _factorial(one()),
      _ => throw FormatException('Unknown function: $name'),
    };
    if (!result.isFinite) {
      throw const FormatException('Result is outside the supported range');
    }
    return result;
  }

  double _sqrt(double value) {
    if (value < 0) {
      throw const FormatException('Square root needs a non-negative value');
    }
    return math.sqrt(value);
  }

  double _round(List<double> args) {
    if (args.isEmpty || args.length > 2) {
      throw const FormatException('round(value, digits) expected');
    }
    final digits = args.length == 1 ? 0 : args[1].round();
    if (digits.abs() > 10) {
      throw const FormatException('Round precision must be between -10 and 10');
    }
    final factor = math.pow(10, digits).toDouble();
    return (args[0] * factor).roundToDouble() / factor;
  }

  double _tan(double degrees) {
    final radians = degrees * math.pi / 180;
    if (math.cos(radians).abs() < 1e-12) {
      throw const FormatException('Tangent is undefined at this angle');
    }
    return math.tan(radians);
  }

  double _log(double value) {
    if (value <= 0) {
      throw const FormatException('Logarithm needs a positive value');
    }
    return math.log(value);
  }

  double _log10(double value) => _log(value) / math.ln10;

  double _pow(double base, double exponent) {
    if (exponent.abs() > 1000) {
      throw const FormatException('Exponent is too large');
    }
    if (base == 0 && exponent < 0) {
      throw const FormatException('Zero cannot have a negative exponent');
    }
    if (base < 0 && exponent != exponent.roundToDouble()) {
      throw const FormatException('A negative value needs a whole-number exponent');
    }
    return math.pow(base, exponent).toDouble();
  }

  double _mod(double left, double right) {
    if (right == 0) {
      throw const FormatException('Cannot modulo by zero');
    }
    return left % right;
  }

  double _min(List<double> values) {
    if (values.isEmpty) {
      throw const FormatException('min requires at least one value');
    }
    return values.reduce((a, b) => math.min(a, b).toDouble());
  }

  double _max(List<double> values) {
    if (values.isEmpty) {
      throw const FormatException('max requires at least one value');
    }
    return values.reduce((a, b) => math.max(a, b).toDouble());
  }

  double _factorial(double value) {
    if (value < 0 || value != value.roundToDouble() || value > 170) {
      throw const FormatException('Factorial needs a whole number from 0 to 170');
    }
    var result = 1.0;
    for (var number = 2; number <= value.toInt(); number++) {
      result *= number;
    }
    return result;
  }

  String? get _current => _index < input.length ? input[_index] : null;

  bool _take(String char) {
    if (_current == char) {
      _index++;
      return true;
    }
    return false;
  }

  void _spaces() {
    while (_current != null && _current!.trim().isEmpty) {
      _index++;
    }
  }

  bool _isDigit(String value) {
    final code = value.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }

  bool _isLetter(String value) {
    final code = value.toLowerCase().codeUnitAt(0);
    return code >= 97 && code <= 122;
  }
}
