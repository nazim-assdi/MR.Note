import 'package:flutter_test/flutter_test.dart';
import 'package:mr_note/calculator_engine.dart';

void main() {
  group('CalculatorEngine', () {
    test('respects multiplication precedence', () {
      expect(CalculatorEngine('2 + 3 * 4').calculate(), 14);
    });
    test('supports parentheses', () {
      expect(CalculatorEngine('(12 + 8) / 4').calculate(), 5);
    });
    test('supports modulo and powers', () {
      expect(CalculatorEngine('9 % 4 + 2 ^ 5').calculate(), 33);
    });
    test('supports unary values', () {
      expect(CalculatorEngine('-4 + 7').calculate(), 3);
    });
    test('rejects division by zero', () {
      expect(() => CalculatorEngine('4 / 0').calculate(), throwsFormatException);
    });
    test('rejects malformed expressions', () {
      expect(() => CalculatorEngine('4 + * 2').calculate(), throwsFormatException);
    });
  });
}
