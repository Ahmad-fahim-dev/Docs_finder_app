import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:docfinder/core/services/database_service.dart';
import 'package:docfinder/core/services/local_embedding_service.dart';
import 'package:docfinder/core/services/storage_permission_service.dart';
import 'package:docfinder/features/documents/domain/import_policy.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

class DocumentScannerService {
  static const int _maxScanErrorDetails = 100;
  static const int _yieldEveryEntries = 64;
  static final DocumentScannerService _instance =
      DocumentScannerService._internal();
  factory DocumentScannerService() => _instance;
  DocumentScannerService._internal();

  final DatabaseService _db = DatabaseService();
  final LocalEmbeddingService _embeddingService = LocalEmbeddingService();
  final StoragePermissionService _storagePermission =
      StoragePermissionService();
  static const MethodChannel _channel = MethodChannel(
    'com.example.docfinder/documents',
  );
  bool _isScanning = false;
  bool _isCopying = false;
  bool _shouldCancel = false;

  bool get isScanning => _isScanning;

  Future<void> cancelScan() async {
    _shouldCancel = true;
    if (_isCopying) {
      await _channel.invokeMethod<bool>('cancelScan');
    }
  }

  Future<ScanResult> scanSelectedFolder({
    void Function(ScanProgress)? onProgress,
  }) async {
    _shouldCancel = false;
    _isCopying = true;
    late final Map<String, Object?>? response;
    try {
      response = await _channel.invokeMapMethod<String, Object?>('scanFolder');
    } finally {
      _isCopying = false;
    }
    if (response == null || response['path'] is! String) {
      throw StateError('Android did not return the selected folder contents.');
    }

    final nativeErrors = (response['errors'] as List<Object?>? ?? const [])
        .whereType<String>()
        .toList();
    if (response['cancelled'] == true) {
      return ScanResult(
        totalFiles: nativeErrors.length,
        indexedFiles: 0,
        errors: nativeErrors.length,
        errorMessages: nativeErrors,
        duration: Duration.zero,
        cancelled: true,
      );
    }
    final privateCopyPath = response['path']! as String;
    await _db.open();
    late final ScanResult indexed;
    try {
      indexed = await scanDocuments(
        rootPath: privateCopyPath,
        onProgress: onProgress,
      );
    } finally {
      await _removeUnindexedCopies(privateCopyPath);
    }
    return ScanResult(
      totalFiles: indexed.totalFiles + nativeErrors.length,
      indexedFiles: indexed.indexedFiles,
      errors: indexed.errors + nativeErrors.length,
      errorMessages: [...nativeErrors, ...indexed.errorMessages],
      warnings: indexed.warnings,
      duration: indexed.duration,
      cancelled: indexed.cancelled,
    );
  }

  Future<ScanResult> scanAllStorage({
    void Function(ScanProgress)? onProgress,
  }) async {
    return _scanRoots(
      rootPaths: await _storagePermission.getAccessibleStorageRoots(),
      wholeStorage: true,
      onProgress: onProgress,
    );
  }

  Future<void> _removeUnindexedCopies(String rootPath) async {
    final root = Directory(rootPath);
    if (!await root.exists()) return;

    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File && !_db.containsPath(entity.absolute.path)) {
        await entity.delete();
      }
    }
    if (await root.list().isEmpty) {
      await root.delete();
    }
  }

  Future<int> clearIndex() async {
    await _db.open();
    final removedCopies =
        await _channel.invokeMethod<bool>('clearPrivateCopies') ?? false;
    if (!removedCopies) {
      throw StateError('Android did not remove the private document copies.');
    }
    final count = await _db.getDocumentCount();
    _db.deleteAllDocuments();
    return count;
  }

  Future<ScanResult> scanDocuments({
    required String rootPath,
    void Function(ScanProgress)? onProgress,
  }) => _scanRoots(
    rootPaths: [rootPath],
    wholeStorage: false,
    onProgress: onProgress,
  );

  Future<ScanResult> _scanRoots({
    required List<String> rootPaths,
    required bool wholeStorage,
    void Function(ScanProgress)? onProgress,
  }) async {
    if (_isScanning) {
      throw StateError('Scan already in progress');
    }

    _isScanning = true;
    _shouldCancel = false;
    final startTime = DateTime.now();
    final errors = <String>[];
    final warnings = <String>[];
    var errorCount = 0;
    var warningCount = 0;
    var totalFiles = 0;
    var indexedFiles = 0;
    var entriesVisited = 0;
    var totalBytes = 0;
    var totalLimitReached = false;

    bool withinScanLimits() =>
        wholeStorage ||
        (entriesVisited < ImportPolicy.maxEntriesPerScan &&
            totalFiles < ImportPolicy.maxFilesPerScan);

    void addError(String message) {
      errorCount++;
      if (errors.length < _maxScanErrorDetails) {
        errors.add(message);
      }
    }

    void addWarning(String message) {
      warningCount++;
      if (warnings.length < _maxScanErrorDetails) {
        warnings.add(message);
      }
    }

    void report(String? currentFile) {
      final progress = ScanProgress(
        totalFiles: totalFiles,
        indexedFiles: indexedFiles,
        errors: errorCount,
        errorMessages: List.unmodifiable(errors),
        warnings: List.unmodifiable(warnings),
        warningCount: warningCount,
        currentFile: currentFile,
        isWholeStorage: wholeStorage,
      );
      onProgress?.call(progress);
    }

    try {
      await _db.open();
      final pending = <(Directory, int)>[];
      for (final rootPath in rootPaths) {
        final root = Directory(rootPath);
        if (await root.exists()) {
          pending.add((root, 0));
        } else {
          addError('Storage root is not available: $rootPath');
        }
      }
      if (pending.isEmpty) {
        throw FileSystemException(
          wholeStorage
              ? 'No shared-storage volume is available.'
              : 'Selected folder is not available.',
          rootPaths.isEmpty ? null : rootPaths.first,
        );
      }

      while (pending.isNotEmpty &&
          !_shouldCancel &&
          withinScanLimits() &&
          !totalLimitReached) {
        final (directory, depth) = pending.removeLast();
        try {
          await for (final entity in directory.list(followLinks: false)) {
            if (_shouldCancel || !withinScanLimits() || totalLimitReached) {
              break;
            }
            entriesVisited++;
            if (entriesVisited % _yieldEveryEntries == 0) {
              await Future<void>.delayed(Duration.zero);
            }

            if (entity is Directory) {
              if (wholeStorage && _isRestrictedAndroidDirectory(entity.path)) {
                continue;
              }
              if (depth < ImportPolicy.maxFolderDepth) {
                pending.add((entity, depth + 1));
              }
              continue;
            }
            if (entity is! File || !ImportPolicy.supportsName(entity.path)) {
              continue;
            }

            totalFiles++;
            try {
              final stat = await entity.stat();
              if (!ImportPolicy.acceptsSize(stat.size)) {
                throw FileSystemException(
                  'File size is outside the supported limit',
                  entity.path,
                );
              }
              if (!wholeStorage &&
                  totalBytes + stat.size > ImportPolicy.maxTotalBytesPerScan) {
                totalLimitReached = true;
                break;
              }
              final bytes = await entity.readAsBytes();
              if (bytes.length > ImportPolicy.maxFileBytes) {
                throw FileSystemException(
                  'File grew beyond the supported size limit',
                  entity.path,
                );
              }
              if (!wholeStorage) totalBytes += bytes.length;
              final ext = ImportPolicy.extensionOf(entity.path);
              final contentHash = sha256.convert(bytes).toString();
              var bodyText = '';
              try {
                bodyText = await _extractText(entity.path, ext, bytes);
              } on Object catch (error) {
                addWarning(
                  'Text could not be extracted from ${entity.path}; '
                  'the file is still indexed by name: $error',
                );
              }
              final document = _db.insertDocument(
                contentHash: contentHash,
                path: entity.absolute.path,
                name: _displayName(entity.path),
                ext: ext,
                size: bytes.length,
                modifiedMs: stat.modified.millisecondsSinceEpoch,
                bodyText: bodyText,
              );
              if (Platform.isAndroid &&
                  !_db.hasEmbedding(
                    documentId: document.id,
                    modelVersion: LocalEmbeddingService.modelVersion,
                  )) {
                try {
                  final vector = await _embeddingService.embed(
                    '${document.name}\n${document.bodyText}',
                  );
                  _db.storeEmbedding(
                    documentId: document.id,
                    modelVersion: LocalEmbeddingService.modelVersion,
                    vector: vector,
                  );
                } on Exception catch (error) {
                  addWarning(
                    'Semantic indexing failed for ${entity.path}: $error',
                  );
                } on StateError catch (error) {
                  addWarning(
                    'Semantic indexing failed for ${entity.path}: $error',
                  );
                } on ArgumentError catch (error) {
                  addWarning(
                    'Semantic indexing failed for ${entity.path}: $error',
                  );
                }
              }
              indexedFiles++;
            } on Object catch (error) {
              addError('Failed to index ${entity.path}: $error');
            }
            report(entity.path);
          }
        } on Object catch (error) {
          addError('Failed to read ${directory.path}: $error');
          report(null);
        }
      }

      if (!wholeStorage && entriesVisited >= ImportPolicy.maxEntriesPerScan) {
        addError('Folder scan stopped at the entry limit.');
      }
      if (!wholeStorage && totalFiles >= ImportPolicy.maxFilesPerScan) {
        addError('Folder scan stopped at the file limit.');
      }
      if (!wholeStorage && totalLimitReached) {
        addError('Folder scan stopped at the total size limit.');
      }
    } finally {
      _isScanning = false;
    }

    if (errorCount > errors.length) {
      errors.add('${errorCount - errors.length} additional errors omitted.');
    }
    if (warningCount > warnings.length) {
      warnings.add(
        '${warningCount - warnings.length} additional extraction warnings omitted.',
      );
    }
    report(null);
    return ScanResult(
      totalFiles: totalFiles,
      indexedFiles: indexedFiles,
      errors: errorCount,
      errorMessages: List.unmodifiable(errors),
      warnings: List.unmodifiable(warnings),
      warningCount: warningCount,
      duration: DateTime.now().difference(startTime),
      cancelled: _shouldCancel,
      isWholeStorage: wholeStorage,
    );
  }

  bool _isRestrictedAndroidDirectory(String path) =>
      p.basename(p.dirname(path)).toLowerCase() == 'android' &&
      const {'data', 'obb'}.contains(p.basename(path).toLowerCase());

  Future<String> _extractText(
    String path,
    String extension,
    List<int> bytes,
  ) async {
    switch (extension) {
      case 'txt':
      case 'md':
      case 'csv':
      case 'tsv':
      case 'json':
      case 'jsonl':
      case 'yaml':
      case 'yml':
      case 'ini':
      case 'conf':
      case 'properties':
      case 'eml':
      case 'sql':
      case 'log':
      case 'text':
      case 'markdown':
        return ImportPolicy.capText(utf8.decode(bytes, allowMalformed: true));
      case 'html':
      case 'htm':
        final html = utf8.decode(bytes, allowMalformed: true);
        final withoutHiddenContent = html.replaceAll(
          RegExp(
            r'<(script|style)\b[^>]*>.*?</\1>',
            caseSensitive: false,
            dotAll: true,
          ),
          ' ',
        );
        return ImportPolicy.capText(
          withoutHiddenContent
              .replaceAll(RegExp(r'<[^>]*>'), ' ')
              .replaceAll(RegExp(r'\s+'), ' '),
        );
      case 'xml':
        return ImportPolicy.capText(
          XmlDocument.parse(utf8.decode(bytes, allowMalformed: true))
              .rootElement
              .innerText,
        );
      case 'rtf':
        final rtf = utf8.decode(bytes, allowMalformed: true);
        return ImportPolicy.capText(
          rtf
              .replaceAll(RegExp(r"\\'[0-9a-fA-F]{2}"), ' ')
              .replaceAll(RegExp(r'\\[a-zA-Z]+-?\d* ?'), ' ')
              .replaceAll(RegExp(r'[{}]'), ' ')
              .replaceAll(RegExp(r'\s+'), ' '),
        );
      case 'docx':
      case 'docm':
      case 'dotx':
      case 'pptx':
      case 'pptm':
      case 'potx':
      case 'xlsx':
      case 'xlsm':
      case 'xltx':
        return _extractOpenXmlText(extension, bytes);
      case 'odt':
      case 'ods':
      case 'odp':
        final archive = ZipDecoder().decodeBytes(bytes);
        final content = archive.findFile('content.xml');
        if (content == null) return '';
        final xml = XmlDocument.parse(utf8.decode(content.content));
        return ImportPolicy.capText(
          [
            ...xml.findAllElements('text:p'),
            ...xml.findAllElements('text:h'),
          ].map((node) => node.innerText).join(' '),
        );
      case 'pdf':
        final document = await PdfDocument.openFile(path);
        try {
          final text = StringBuffer();
          final pageCount = document.pages.length < ImportPolicy.maxPdfPages
              ? document.pages.length
              : ImportPolicy.maxPdfPages;
          for (final page in document.pages.take(pageCount)) {
            if (text.length >= ImportPolicy.maxTextCharacters) break;
            final pageText = await page.loadSearchText() ?? '';
            text.write(pageText);
            text.write(' ');
          }
          return ImportPolicy.capText(text.toString());
        } finally {
          await document.dispose();
        }
      default:
        return '';
    }
  }

  String _extractOpenXmlText(String extension, List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    if (const {'docx', 'docm', 'dotx'}.contains(extension)) {
      final document = archive.findFile('word/document.xml');
      if (document == null) return '';
      final xml = XmlDocument.parse(utf8.decode(document.content));
      return ImportPolicy.capText(
        xml.findAllElements('w:t').map((node) => node.innerText).join(' '),
      );
    }

    if (const {'pptx', 'pptm', 'potx'}.contains(extension)) {
      final slides =
          archive.files
              .where(
                (file) =>
                    RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(file.name),
              )
              .toList()
            ..sort((left, right) => left.name.compareTo(right.name));
      final text = StringBuffer();
      for (final slide in slides) {
        final xml = XmlDocument.parse(utf8.decode(slide.content));
        text.write(
          xml.findAllElements('a:t').map((node) => node.innerText).join(' '),
        );
        text.write(' ');
        if (text.length >= ImportPolicy.maxTextCharacters) break;
      }
      return ImportPolicy.capText(text.toString());
    }

    final sharedStringsFile = archive.findFile('xl/sharedStrings.xml');
    final sharedStrings = sharedStringsFile == null
        ? <String>[]
        : XmlDocument.parse(utf8.decode(sharedStringsFile.content))
              .findAllElements('si')
              .map(
                (item) => item
                    .findAllElements('t')
                    .map((node) => node.innerText)
                    .join(),
              )
              .toList();
    final worksheets =
        archive.files
            .where(
              (file) =>
                  RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(file.name),
            )
            .toList()
          ..sort((left, right) => left.name.compareTo(right.name));
    final text = StringBuffer();
    for (final worksheet in worksheets) {
      final xml = XmlDocument.parse(utf8.decode(worksheet.content));
      for (final cell in xml.findAllElements('c')) {
        final type = cell.getAttribute('t');
        final value = cell.findElements('v').firstOrNull?.innerText;
        if (type == 's' && value != null) {
          final index = int.tryParse(value);
          if (index != null && index >= 0 && index < sharedStrings.length) {
            text.write(sharedStrings[index]);
          }
        } else if (type == 'inlineStr') {
          text.write(
            cell.findAllElements('t').map((node) => node.innerText).join(),
          );
        } else if (value != null) {
          text.write(value);
        }
        text.write(' ');
        if (text.length >= ImportPolicy.maxTextCharacters) {
          return ImportPolicy.capText(text.toString());
        }
      }
    }
    return ImportPolicy.capText(text.toString());
  }

  String _displayName(String path) {
    final name = p.basename(path);
    final marker = RegExp(r'^[0-9a-f]{64}__(.+)$').firstMatch(name);
    return marker?.group(1) ?? name;
  }
}

class ScanProgress {
  final int totalFiles;
  final int indexedFiles;
  final int errors;
  final List<String> errorMessages;
  final List<String> warnings;
  final int warningCount;
  final String? currentFile;
  final bool isWholeStorage;

  ScanProgress({
    required this.totalFiles,
    required this.indexedFiles,
    required this.errors,
    required this.errorMessages,
    this.warnings = const [],
    this.warningCount = 0,
    this.currentFile,
    this.isWholeStorage = false,
  });

  double get progress => totalFiles > 0 ? indexedFiles / totalFiles : 0.0;

  String get statusMessage => currentFile == null
      ? 'Scanning...'
      : 'Indexing: ${p.basename(currentFile!)}';
}

class ScanResult {
  final int totalFiles;
  final int indexedFiles;
  final int errors;
  final List<String> errorMessages;
  final List<String> warnings;
  final int warningCount;
  final Duration duration;
  final bool cancelled;
  final bool isWholeStorage;

  ScanResult({
    required this.totalFiles,
    required this.indexedFiles,
    required this.errors,
    required this.errorMessages,
    required this.duration,
    this.warnings = const [],
    this.warningCount = 0,
    this.cancelled = false,
    this.isWholeStorage = false,
  });

  bool get success => errors == 0;
}
