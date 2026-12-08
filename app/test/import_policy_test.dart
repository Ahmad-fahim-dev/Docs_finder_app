import 'package:docfinder/features/documents/domain/import_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('document import boundaries', () {
    test('accepts supported document formats case-insensitively', () {
      for (final name in [
        'lease.PDF',
        'notes.docx',
        'readme.TXT',
        'log.md',
        'a.csv',
        'slides.ppt',
        'slides.pptx',
        'slides.pptm',
        'workbook.xls',
        'workbook.xlsx',
        'workbook.xlsm',
        'letter.doc',
        'letter.docm',
        'report.odt',
        'data.json',
        'contacts.tsv',
        'mail.eml',
        'settings.yaml',
        'notes.properties',
      ]) {
        expect(ImportPolicy.supportsName(name), isTrue, reason: name);
      }
      for (final name in ['image.png', 'file', '.pdf']) {
        expect(ImportPolicy.supportsName(name), isFalse, reason: name);
      }
    });

    test('accepts only positive files no larger than 20 MiB', () {
      expect(ImportPolicy.acceptsSize(1), isTrue);
      expect(ImportPolicy.acceptsSize(ImportPolicy.maxFileBytes), isTrue);
      expect(ImportPolicy.acceptsSize(0), isFalse);
      expect(ImportPolicy.acceptsSize(ImportPolicy.maxFileBytes + 1), isFalse);
    });

    test('caps extracted text and validates content hashes', () {
      expect(ImportPolicy.capText('known text'), 'known text');
      expect(
        ImportPolicy.capText(
          List.filled(ImportPolicy.maxTextCharacters + 1, 'x').join(),
        ).length,
        ImportPolicy.maxTextCharacters,
      );
      expect(ImportPolicy.isSha256(List.filled(64, 'a').join()), isTrue);
      expect(ImportPolicy.isSha256(List.filled(64, 'A').join()), isFalse);
      expect(ImportPolicy.isSha256(List.filled(63, 'a').join()), isFalse);
    });
  });

  test('builds safe full-text expressions from user input', () {
    expect(ImportPolicy.ftsExpression('rent " OR * --'), '"rent"*');
    expect(ImportPolicy.ftsExpression(''), isNull);
    expect(ImportPolicy.ftsExpression('a 7'), isNull);
  });
}
