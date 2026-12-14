import 'package:flutter_test/flutter_test.dart';
import 'package:mr_note/spreadsheet_engine.dart';

void main() {
  group('SpreadsheetEngine', () {
    test('evaluates cell references and arithmetic', () {
      final sheet = SpreadsheetEngine({'A1': '12', 'A2': '8', 'B1': '=A1+A2*2'});
      expect(sheet.evaluate('B1'), 28);
      expect(sheet.display('B1'), '28');
    });

    test('supports SUM and AVERAGE ranges', () {
      final sheet = SpreadsheetEngine({
        'B2': '100',
        'B3': '50',
        'B4': '-25',
        'C2': '=SUM(B2:B4)',
        'C3': '=AVERAGE(B2:B4)',
      });
      expect(sheet.evaluate('C2'), 125);
      expect(sheet.evaluate('C3'), closeTo(41.6666666667, 0.000001));
    });

    test('supports MIN, MAX and COUNT ranges', () {
      final sheet = SpreadsheetEngine({
        'A1': '12',
        'A2': '4',
        'A3': 'not a number',
        'B1': '=MIN(A1:A3)',
        'B2': '=MAX(A1:A3)',
        'B3': '=COUNT(A1:A3)',
      });
      expect(sheet.display('B1'), '4');
      expect(sheet.display('B2'), '12');
      expect(sheet.display('B3'), '2');
    });

    test('supports multi-letter column references', () {
      final sheet = SpreadsheetEngine({
        'AA1': '11',
        'AB1': '4',
        'AC1': '=AA1+AB1',
      });
      expect(sheet.display('AC1'), '15');
    });

    test('supports PRODUCT and MEDIAN range formulas', () {
      final sheet = SpreadsheetEngine({
        'A1': '2',
        'A2': '4',
        'A3': '6',
        'B1': '=PRODUCT(A1:A3)',
        'B2': '=MEDIAN(A1:A3)',
      });
      expect(sheet.display('B1'), '48');
      expect(sheet.display('B2'), '4');
    });

    test('supports common scalar math functions', () {
      final sheet = SpreadsheetEngine({
        'A1': '=ABS(-7)',
        'A2': '=SQRT(81)',
        'A3': '=ROUND(2.356,2)',
        'A4': '=POWER(3,3)',
      });
      expect(sheet.display('A1'), '7');
      expect(sheet.display('A2'), '9');
      expect(sheet.display('A3'), '2.36');
      expect(sheet.display('A4'), '27');
    });

    test('detects circular references', () {
      final sheet = SpreadsheetEngine({'A1': '=B1+1', 'B1': '=A1+1'});
      expect(() => sheet.evaluate('A1'), throwsFormatException);
    });
  });
}
