import 'package:flutter_test/flutter_test.dart';
import 'package:mr_note/calculator_engine.dart';

void main() {
  group('CalculatorEngine', () {
    test('respects multiplication precedence', () {
      expect(CalculatorEngine('2 + 3 * 4').calculate(), 14);
    });

    test('supports parentheses and nested expressions', () {
      expect(CalculatorEngine('(12 + 8) / 4').calculate(), 5);
      expect(CalculatorEngine('2 * (3 + (4 * 2))').calculate(), 22);
    });

    test('supports integer and fractional powers', () {
      expect(CalculatorEngine('2 ^ 5').calculate(), 32);
      expect(CalculatorEngine('9 ^ 0.5').calculate(), 3);
      expect(CalculatorEngine('2 ^ 3 ^ 2').calculate(), 512);
      expect(CalculatorEngine('-2^2').calculate(), -4);
    });

    test('supports modulo and percentage', () {
      expect(CalculatorEngine('9 % 4').calculate(), 1);
      expect(CalculatorEngine('200 * 10%').calculate(), 20);
      expect(CalculatorEngine('25% + 1').calculate(), 1.25);
      expect(CalculatorEngine('mod(9, 4)').calculate(), 1);\n      expect(CalculatorEngine('pow(3, 3)').calculate(), 27);
    });

    test('supports unary values and calculator symbols', () {
      expect(CalculatorEngine('-4 + 7').calculate(), 3);
      expect(CalculatorEngine('12 × 2 ÷ 3').calculate(), 8);
      expect(CalculatorEngine('−4 + 7').calculate(), 3);
    });

    test('supports constants and common scientific functions', () {
      expect(CalculatorEngine('pi').calculate(), closeTo(3.141592653589793, 1e-12));
      expect(CalculatorEngine('2 * e').calculate(), closeTo(5.4365636569, 1e-9));
      expect(CalculatorEngine('sqrt(81)').calculate(), 9);
      expect(CalculatorEngine('abs(-7)').calculate(), 7);
      expect(CalculatorEngine('round(2.356, 2)').calculate(), 2.36);
      expect(CalculatorEngine('sin(30)').calculate(), closeTo(0.5, 1e-12));
      expect(CalculatorEngine('log(100)').calculate(), closeTo(2, 1e-12));
      expect(CalculatorEngine('fact(5)').calculate(), 120);\n      expect(CalculatorEngine('min(5, 2, 8)').calculate(), 2);\n      expect(CalculatorEngine('max(5, 2, 8)').calculate(), 8);\n      expect(CalculatorEngine('2 * π').calculate(), closeTo(6.28318530718, 1e-10));\n      expect(CalculatorEngine('10−3').calculate(), 7);
    });

    test('rejects division and modulo by zero', () {
      expect(() => CalculatorEngine('4 / 0').calculate(), throwsFormatException);
      expect(() => CalculatorEngine('4 % 0').calculate(), throwsFormatException);
    });

    test('rejects invalid square roots, powers and angles', () {
      expect(() => CalculatorEngine('sqrt(-1)').calculate(), throwsFormatException);
      expect(() => CalculatorEngine('(-2)^0.5').calculate(), throwsFormatException);
      expect(() => CalculatorEngine('tan(90)').calculate(), throwsFormatException);
    });

    test('rejects malformed or incomplete expressions', () {
      expect(() => CalculatorEngine('4 + * 2').calculate(), throwsFormatException);
      expect(() => CalculatorEngine('(2 + 3').calculate(), throwsFormatException);
      expect(() => CalculatorEngine('unknown(3)').calculate(), throwsFormatException);
      expect(() => CalculatorEngine('2 +').calculate(), throwsFormatException);
    });

    test('rejects non-finite results', () {
      expect(() => CalculatorEngine('10^1000').calculate(), throwsFormatException);
    });
  });
}
