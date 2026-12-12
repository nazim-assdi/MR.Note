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

    test('detects circular references', () {
      final sheet = SpreadsheetEngine({'A1': '=B1+1', 'B1': '=A1+1'});
      expect(() => sheet.evaluate('A1'), throwsFormatException);
    });
  });
}
