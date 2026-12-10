class CalculatorEngine {
  CalculatorEngine(this.input);
  final String input;
  int _index = 0;

  double calculate() {
    final value = _expression();
    _spaces();
    if (_index != input.length) throw const FormatException('Unexpected input');
    if (!value.isFinite) throw const FormatException('Result is not finite');
    return value;
  }

  double _expression() {
    var value = _term();
    while (true) {
      _spaces();
      if (_take('+')) {
        value += _term();
      } else if (_take('-')) {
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
      if (_take('*')) {
        value *= _unary();
      } else if (_take('/')) {
        final divisor = _unary();
        if (divisor == 0) throw const FormatException('Cannot divide by zero');
        value /= divisor;
      } else if (_take('%')) {
        final divisor = _unary();
        if (divisor == 0) throw const FormatException('Cannot modulo by zero');
        value %= divisor;
      } else {
        return value;
      }
    }
  }

  double _unary() {
    _spaces();
    if (_take('+')) return _unary();
    if (_take('-')) return -_unary();
    return _power();
  }

  double _power() {
    var base = _primary();
    _spaces();
    if (_take('^')) base = _pow(base, _unary());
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
    final start = _index;
    var hasDigit = false;
    while (_index < input.length && _isDigit(input[_index])) {
      _index++;
      hasDigit = true;
    }
    if (_index < input.length && input[_index] == '.') {
      _index++;
      while (_index < input.length && _isDigit(input[_index])) {
        _index++;
        hasDigit = true;
      }
    }
    if (!hasDigit) throw const FormatException('Enter a valid number');
    final value = double.tryParse(input.substring(start, _index));
    if (value == null) throw const FormatException('Invalid number');
    return value;
  }

  double _pow(double base, double exponent) {
    final result = _integerPower(base, exponent);
    if (result == null) throw const FormatException('Unsupported power');
    return result;
  }

  double? _integerPower(double base, double exponent) {
    if (exponent.abs() > 1000) return null;
    if (exponent == exponent.roundToDouble()) {
      return _powInt(base, exponent.toInt());
    }
    if (base < 0) return null;
    return _powFractional(base, exponent);
  }

  double _powInt(double base, int exponent) {
    if (exponent == 0) return 1;
    if (exponent < 0) return 1 / _powInt(base, -exponent);
    var result = 1.0;
    var factor = base;
    var power = exponent;
    while (power > 0) {
      if (power.isOdd) result *= factor;
      factor *= factor;
      power >>= 1;
    }
    return result;
  }

  double _powFractional(double base, double exponent) {
    // Fractional powers are intentionally outside this lightweight calculator's scope.
    throw const FormatException('Use a whole-number exponent');
  }

  bool _take(String char) {
    if (_index < input.length && input[_index] == char) {
      _index++;
      return true;
    }
    return false;
  }

  void _spaces() {
    while (_index < input.length && input[_index].trim().isEmpty) {
      _index++;
    }
  }

  bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
}
