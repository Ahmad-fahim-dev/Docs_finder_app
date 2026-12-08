import 'dart:io';
import 'dart:typed_data';

import 'package:docfinder/core/services/database_service.dart';
import 'package:docfinder/core/services/local_embedding_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final database = DatabaseService();
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('docfinder-db-');
    await database.open(
      databasePath: p.join(temporaryDirectory.path, 'test.db'),
    );
  });

  tearDown(() async {
    database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'indexes documents, updates changed paths, and removes FTS rows',
    () async {
      final first = database.insertDocument(
        contentHash: List.filled(64, 'a').join(),
        path: p.join(temporaryDirectory.path, 'lease.txt'),
        name: 'lease.txt',
        ext: 'txt',
        size: 12,
        modifiedMs: 1000,
        bodyText: 'lease renewal terms',
      );
      expect(database.search(query: 'lease'), hasLength(1));

      final updated = database.insertDocument(
        contentHash: List.filled(64, 'b').join(),
        path: first.path,
        name: 'lease.txt',
        ext: 'txt',
        size: 13,
        modifiedMs: 2000,
        bodyText: 'renewed copy',
      );
      expect(updated.id, first.id);
      expect(await database.getDocumentCount(), 1);
      expect(database.search(query: 'lease'), isEmpty);
      expect(database.search(query: 'renewed'), hasLength(1));

      database.deleteDocument(updated.id);
      expect(database.search(query: 'renewed'), isEmpty);
    },
  );

  test(
    'deduplicates identical content across selected-folder copies',
    () async {
      final hash = List.filled(64, 'c').join();
      final first = database.insertDocument(
        contentHash: hash,
        path: p.join(temporaryDirectory.path, 'first.txt'),
        name: 'first.txt',
        ext: 'txt',
        size: 4,
        modifiedMs: 1000,
        bodyText: 'same content',
      );
      final duplicate = database.insertDocument(
        contentHash: hash,
        path: p.join(temporaryDirectory.path, 'second.txt'),
        name: 'second.txt',
        ext: 'txt',
        size: 4,
        modifiedMs: 1000,
        bodyText: 'same content',
      );

      expect(duplicate.id, first.id);
      expect(await database.getDocumentCount(), 1);
    },
  );

  test('ranks stored embeddings by cosine similarity and filters file types',
      () async {
    final textFile = database.insertDocument(
      contentHash: List.filled(64, 'd').join(),
      path: p.join(temporaryDirectory.path, 'text.txt'),
      name: 'text.txt',
      ext: 'txt',
      size: 4,
      modifiedMs: 1000,
      bodyText: 'text document',
    );
    final csvFile = database.insertDocument(
      contentHash: List.filled(64, 'e').join(),
      path: p.join(temporaryDirectory.path, 'table.csv'),
      name: 'table.csv',
      ext: 'csv',
      size: 4,
      modifiedMs: 2000,
      bodyText: 'spreadsheet',
    );
    final firstVector = Float32List(LocalEmbeddingService.dimensions)
      ..[0] = 1;
    final secondVector = Float32List(LocalEmbeddingService.dimensions)
      ..[1] = 1;
    database.storeEmbedding(
      documentId: textFile.id,
      modelVersion: LocalEmbeddingService.modelVersion,
      vector: firstVector,
    );
    database.storeEmbedding(
      documentId: csvFile.id,
      modelVersion: LocalEmbeddingService.modelVersion,
      vector: secondVector,
    );

    final matches = await database.searchByEmbedding(
      queryVector: secondVector,
      modelVersion: LocalEmbeddingService.modelVersion,
    );
    final csvMatches = await database.searchByEmbedding(
      queryVector: secondVector,
      modelVersion: LocalEmbeddingService.modelVersion,
      fileTypes: const ['csv'],
    );

    expect(matches.map((match) => match.$1.id), [csvFile.id, textFile.id]);
    expect(matches.first.$2, closeTo(1, 0.0001));
    expect(csvMatches.map((match) => match.$1.id), [csvFile.id]);
  });

  test('changed documents invalidate their previous embedding', () async {
    final original = database.insertDocument(
      contentHash: List.filled(64, 'f').join(),
      path: p.join(temporaryDirectory.path, 'changed.txt'),
      name: 'changed.txt',
      ext: 'txt',
      size: 4,
      modifiedMs: 1000,
      bodyText: 'old document',
    );
    database.storeEmbedding(
      documentId: original.id,
      modelVersion: LocalEmbeddingService.modelVersion,
      vector: Float32List(LocalEmbeddingService.dimensions)..[0] = 1,
    );

    database.insertDocument(
      contentHash: List.filled(64, 'a').join(),
      path: original.path,
      name: 'changed.txt',
      ext: 'txt',
      size: 5,
      modifiedMs: 2000,
      bodyText: 'new document',
    );

    final missing = await database.getDocumentsMissingEmbeddings(
      modelVersion: LocalEmbeddingService.modelVersion,
      afterId: 0,
    );
    expect(missing.map((document) => document.id), [original.id]);
  });
}
