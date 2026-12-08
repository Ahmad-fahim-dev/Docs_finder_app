import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:docfinder/core/services/database_service.dart';
import 'package:docfinder/core/services/document_scanner_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.docfinder/documents');
  final database = DatabaseService();
  final scanner = DocumentScannerService();
  late Directory temporaryDirectory;
  late Directory scanDirectory;
  late Map<String, Object?> scanResponse;

  setUpAll(() async {
    await pdfrxFlutterInitialize();
  });

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'docfinder-scan-',
    );
    scanDirectory = Directory(p.join(temporaryDirectory.path, 'incoming'));
    await scanDirectory.create();
    await database.open(
      databasePath: p.join(temporaryDirectory.path, 'docfinder.db'),
    );
    scanResponse = {
      'path': scanDirectory.path,
      'errors': <String>[],
      'cancelled': false,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'scanFolder') return scanResponse;
          if (call.method == 'accessibleStorageRoots') {
            return [scanDirectory.path];
          }
          if (call.method == 'clearPrivateCopies') return true;
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  void seedRetainedDocument() {
    database.insertDocument(
      contentHash: List.filled(64, 'a').join(),
      path: p.join(temporaryDirectory.path, 'retained.txt'),
      name: 'retained.txt',
      ext: 'txt',
      size: 23,
      modifiedMs: 1000,
      bodyText: 'retained original terms',
    );
  }

  test(
    'imports text, makes it searchable, and retains its private open path',
    () async {
      final source = File(p.join(scanDirectory.path, 'invoice.txt'));
      await source.writeAsString(
        'invoice reference violet-archive-731',
        encoding: utf8,
      );

      final result = await scanner.scanSelectedFolder();
      final matches = database.search(query: 'violet-archive');

      expect(result.indexedFiles, 1);
      expect(matches, hasLength(1));
      expect(matches.single.name, 'invoice.txt');
      expect(matches.single.bodyText, contains('violet-archive-731'));
      expect(await File(matches.single.path).exists(), isTrue);
    },
  );

  test('whole-storage scan indexes more than 500 files in place and skips '
      'restricted Android directories', () async {
    for (var index = 0; index < 501; index++) {
      await File(p.join(scanDirectory.path, 'storage-$index.txt'))
          .writeAsString('whole-storage-marker-$index');
    }
    final privateData = Directory(
      p.join(scanDirectory.path, 'Android', 'data'),
    );
    final restrictedObb = Directory(
      p.join(scanDirectory.path, 'Android', 'obb'),
    );
    final sharedMedia = Directory(
      p.join(scanDirectory.path, 'Android', 'media'),
    );
    await privateData.create(recursive: true);
    await restrictedObb.create(recursive: true);
    await sharedMedia.create(recursive: true);
    await File(p.join(privateData.path, 'private.txt'))
        .writeAsString('restricted-private-marker');
    await File(p.join(restrictedObb.path, 'obb.txt'))
        .writeAsString('restricted-obb-marker');
    final mediaDocument = File(p.join(sharedMedia.path, 'shared.txt'));
    await mediaDocument.writeAsString('shared-media-marker');

    final result = await scanner.scanAllStorage();
    final matches = database.search(query: '500');

    expect(result.isWholeStorage, isTrue);
    expect(result.totalFiles, 502);
    expect(result.indexedFiles, 502);
    expect(await database.getDocumentCount(), 502);
    expect(matches, hasLength(1));
    expect(matches.single.path, p.join(scanDirectory.path, 'storage-500.txt'));
    expect(await File(matches.single.path).exists(), isTrue);
    expect(database.search(query: 'restricted-private-marker'), isEmpty);
    expect(database.search(query: 'restricted-obb-marker'), isEmpty);
    expect(database.search(query: 'shared-media-marker'), hasLength(1));

    await scanner.clearIndex();

    expect(await database.getDocumentCount(), 0);
    expect(await mediaDocument.exists(), isTrue);
  });

  test('cancelled whole-storage scan keeps indexed originals', () async {
    seedRetainedDocument();
    final source = File(p.join(scanDirectory.path, 'partial.txt'));
    await source.writeAsString('partial whole storage result');
    var requestedCancel = false;

    final result = await scanner.scanAllStorage(
      onProgress: (progress) {
        if (!requestedCancel && progress.totalFiles == 1) {
          requestedCancel = true;
          unawaited(scanner.cancelScan());
        }
      },
    );

    expect(result.cancelled, isTrue);
    expect(await database.getDocumentCount(), 2);
    expect(await source.exists(), isTrue);
    expect(database.search(query: 'partial'), hasLength(1));
  });

  test('extracts searchable text from a synthetic DOCX fixture', () async {
    final archive = Archive()
      ..add(
        ArchiveFile.bytes(
          'word/document.xml',
          utf8.encode(
            '<w:document xmlns:w="urn:word">'
            '<w:body><w:p><w:r><w:t>copper-archive-942</w:t></w:r></w:p>'
            '</w:body></w:document>',
          ),
        ),
      );
    final fixture = ZipEncoder().encode(archive);
    final docx = File(p.join(scanDirectory.path, 'fixture.docx'));
    await docx.writeAsBytes(fixture);

    final result = await scanner.scanSelectedFolder();
    final matches = database.search(query: 'copper-archive');

    expect(result.indexedFiles, 1);
    expect(matches, hasLength(1));
    expect(matches.single.bodyText, contains('copper-archive-942'));
  });

  test('extracts searchable text from a synthetic PDF fixture', () async {
    final pdf = File(p.join(scanDirectory.path, 'fixture.pdf'));
    await pdf.writeAsBytes(
      _pdfFixture('BT /F1 18 Tf 40 200 Td (quartz-vault-618) Tj ET'),
    );

    final result = await scanner.scanSelectedFolder();
    final matches = database.search(query: 'quartz-vault');

    expect(result.indexedFiles, 1);
    expect(matches, hasLength(1));
    expect(matches.single.bodyText, contains('quartz-vault-618'));
  });

  test('indexes searchable text from Markdown and CSV files', () async {
    await File(p.join(scanDirectory.path, 'notes.md'))
        .writeAsString('# Notes\namber-ledger-548');
    await File(p.join(scanDirectory.path, 'records.csv'))
        .writeAsString('name,value\naccount,cobalt-record-209');

    final result = await scanner.scanSelectedFolder();
    final markdownMatches = database.search(query: 'amber-ledger');
    final csvMatches = database.search(query: 'cobalt-record');

    expect(result.indexedFiles, 2);
    expect(markdownMatches, hasLength(1));
    expect(csvMatches, hasLength(1));
    expect(markdownMatches.single.ext, 'md');
    expect(csvMatches.single.ext, 'csv');
  });

  test('extracts searchable text from PowerPoint and Excel files', () async {
    final presentationArchive = Archive()
      ..add(
        ArchiveFile.bytes(
          'ppt/slides/slide1.xml',
          utf8.encode(
            '<p:sld xmlns:p="urn:presentation" xmlns:a="urn:drawing">'
            '<a:t>violet-slide-451</a:t></p:sld>',
          ),
        ),
      );
    final spreadsheetArchive = Archive()
      ..add(
        ArchiveFile.bytes(
          'xl/sharedStrings.xml',
          utf8.encode(
            '<sst xmlns="urn:spreadsheet"><si><t>copper-cell-862</t></si></sst>',
          ),
        ),
      )
      ..add(
        ArchiveFile.bytes(
          'xl/worksheets/sheet1.xml',
          utf8.encode(
            '<worksheet xmlns="urn:spreadsheet"><sheetData>'
            '<row><c r="A1" t="s"><v>0</v></c></row>'
            '</sheetData></worksheet>',
          ),
        ),
      );
    await File(p.join(scanDirectory.path, 'slides.pptx'))
        .writeAsBytes(ZipEncoder().encode(presentationArchive));
    await File(p.join(scanDirectory.path, 'ledger.xlsx'))
        .writeAsBytes(ZipEncoder().encode(spreadsheetArchive));

    final result = await scanner.scanSelectedFolder();
    final presentationMatches = database.search(query: 'violet-slide');
    final spreadsheetMatches = database.search(query: 'copper-cell');

    expect(result.indexedFiles, 2);
    expect(presentationMatches, hasLength(1));
    expect(presentationMatches.single.ext, 'pptx');
    expect(spreadsheetMatches, hasLength(1));
    expect(spreadsheetMatches.single.ext, 'xlsx');
  });

  test('indexes an image-only PDF with no extracted text', () async {
    final pdf = File(p.join(scanDirectory.path, 'image-only.pdf'));
    await pdf.writeAsBytes(_pdfFixture('q 30 30 200 200 re f Q'));

    final result = await scanner.scanSelectedFolder();
    final documents = await database.getAllDocuments();

    expect(result.indexedFiles, 1);
    expect(documents, hasLength(1));
    expect(documents.single.bodyText, isEmpty);
    expect(database.search(query: 'nonexistent'), isEmpty);
  });

  test(
    'indexes malformed documents by filename and preserves prior documents',
    () async {
      seedRetainedDocument();
      final badCopy = File(p.join(scanDirectory.path, 'broken.docx'));
      await badCopy.writeAsBytes([1, 2, 3]);

      final result = await scanner.scanSelectedFolder();

      expect(result.errors, 0);
      expect(result.warningCount, 1);
      expect(await database.getDocumentCount(), 2);
      expect(database.search(query: 'retained'), hasLength(1));
      expect(database.search(query: 'broken'), hasLength(1));
      expect(await badCopy.exists(), isTrue);
    },
  );

  test('cancelled folder copy preserves prior documents', () async {
    seedRetainedDocument();
    scanResponse['cancelled'] = true;

    final result = await scanner.scanSelectedFolder();

    expect(result.cancelled, isTrue);
    expect(await database.getDocumentCount(), 1);
    expect(database.search(query: 'retained'), hasLength(1));
  });

  test(
    'duplicate import copy is removed while the indexed copy is retained',
    () async {
      final bytes = utf8.encode('same document content');
      final existingCopy = File(
        p.join(temporaryDirectory.path, 'existing.txt'),
      );
      await existingCopy.writeAsBytes(bytes);
      database.insertDocument(
        contentHash: sha256.convert(bytes).toString(),
        path: existingCopy.path,
        name: 'existing.txt',
        ext: 'txt',
        size: bytes.length,
        modifiedMs: 1000,
        bodyText: 'same document content',
      );
      final duplicateCopy = File(p.join(scanDirectory.path, 'duplicate.txt'));
      await duplicateCopy.writeAsBytes(bytes);

      final result = await scanner.scanSelectedFolder();

      expect(result.indexedFiles, 1);
      expect(await database.getDocumentCount(), 1);
      expect(await existingCopy.exists(), isTrue);
      expect(await duplicateCopy.exists(), isFalse);
    },
  );
}

List<int> _pdfFixture(String pageContents) {
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 300] '
        '/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Length ${ascii.encode(pageContents).length} >>\n'
        'stream\n$pageContents\nendstream',
  ];
  final bytes = <int>[...ascii.encode('%PDF-1.4\n')];
  final offsets = <int>[];
  for (var index = 0; index < objects.length; index++) {
    offsets.add(bytes.length);
    bytes.addAll(
      ascii.encode('${index + 1} 0 obj\n${objects[index]}\nendobj\n'),
    );
  }
  final crossReferenceOffset = bytes.length;
  bytes.addAll(ascii.encode('xref\n0 ${objects.length + 1}\n'));
  bytes.addAll(ascii.encode('0000000000 65535 f \n'));
  for (final offset in offsets) {
    bytes.addAll(
      ascii.encode('${offset.toString().padLeft(10, '0')} 00000 n \n'),
    );
  }
  bytes.addAll(
    ascii.encode(
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$crossReferenceOffset\n%%EOF',
    ),
  );
  return bytes;
}
