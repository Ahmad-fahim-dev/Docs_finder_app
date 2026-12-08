import 'dart:io';
import 'dart:typed_data';

import 'package:docfinder/features/documents/domain/import_policy.dart';
import 'package:docfinder/features/documents/domain/document_model.dart';
import 'package:docfinder/core/services/local_embedding_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();
  factory DatabaseService() => instance;

  Database? _db;

  Database get _database {
    final database = _db;
    if (database == null) {
      throw StateError('Database is not open.');
    }
    return database;
  }

  Future<void> open({String? databasePath}) async {
    if (_db != null) return;
    late final String resolvedPath;
    if (databasePath == null) {
      final directory = await getApplicationSupportDirectory();
      await directory.create(recursive: true);
      resolvedPath = p.join(directory.path, 'docfinder.db');
    } else {
      await Directory(p.dirname(databasePath)).create(recursive: true);
      resolvedPath = databasePath;
    }
    final database = sqlite3.open(resolvedPath);
    _db = database;
    database.execute('PRAGMA journal_mode = WAL');
    database.execute('PRAGMA synchronous = NORMAL');
    database.execute('PRAGMA foreign_keys = ON');
    _createSchema(database);
  }

  void _createSchema(Database database) {
    database.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content_hash TEXT NOT NULL UNIQUE,
        path TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        ext TEXT NOT NULL,
        size INTEGER NOT NULL CHECK(size > 0),
        modified_ms INTEGER NOT NULL,
        body_text TEXT NOT NULL DEFAULT ''
      )
    ''');
    database.execute('''
      CREATE TABLE IF NOT EXISTS document_embeddings (
        document_id INTEGER PRIMARY KEY REFERENCES documents(id) ON DELETE CASCADE,
        model_version TEXT NOT NULL,
        vector BLOB NOT NULL
      )
    ''');
    database.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS documents_fts USING fts5(
        name,
        body_text,
        content='documents',
        content_rowid='id',
        tokenize="unicode61 remove_diacritics 1"
      )
    ''');
    database.execute('''
      CREATE TRIGGER IF NOT EXISTS documents_ai AFTER INSERT ON documents BEGIN
        INSERT INTO documents_fts(rowid, name, body_text)
        VALUES (new.id, new.name, new.body_text);
      END
    ''');
    database.execute('''
      CREATE TRIGGER IF NOT EXISTS documents_ad AFTER DELETE ON documents BEGIN
        INSERT INTO documents_fts(documents_fts, rowid, name, body_text)
        VALUES ('delete', old.id, old.name, old.body_text);
      END
    ''');
    database.execute('''
      CREATE TRIGGER IF NOT EXISTS documents_au AFTER UPDATE ON documents BEGIN
        INSERT INTO documents_fts(documents_fts, rowid, name, body_text)
        VALUES ('delete', old.id, old.name, old.body_text);
        INSERT INTO documents_fts(rowid, name, body_text)
        VALUES (new.id, new.name, new.body_text);
      END
    ''');
  }

  DocumentModel? findByHash(String hash) {
    final rows = _database.select(
      'SELECT * FROM documents WHERE content_hash = ? LIMIT 1',
      [hash],
    );
    return rows.isEmpty ? null : DocumentModel.fromRow(rows.first);
  }

  bool containsPath(String path) {
    final rows = _database.select(
      'SELECT 1 FROM documents WHERE path = ? LIMIT 1',
      [path],
    );
    return rows.isNotEmpty;
  }

  DocumentModel insertDocument({
    required String contentHash,
    required String path,
    required String name,
    required String ext,
    required int size,
    required int modifiedMs,
    required String bodyText,
  }) {
    if (!ImportPolicy.isSha256(contentHash)) {
      throw ArgumentError.value(contentHash, 'contentHash', 'Must be SHA-256.');
    }
    if (!ImportPolicy.supportedExtensions.contains(ext.toLowerCase())) {
      throw ArgumentError.value(ext, 'ext', 'Unsupported document format.');
    }
    if (!ImportPolicy.acceptsSize(size)) {
      throw ArgumentError.value(
        size,
        'size',
        'Document size is outside limits.',
      );
    }

    final db = _database;
    final existingByHash = db.select(
      'SELECT * FROM documents WHERE content_hash = ? LIMIT 1',
      [contentHash],
    );
    if (existingByHash.isNotEmpty) {
      return DocumentModel.fromRow(existingByHash.first);
    }

    final existingByPath = db.select(
      'SELECT id FROM documents WHERE path = ? LIMIT 1',
      [path],
    );
    final values = [
      contentHash,
      name,
      ext.toLowerCase(),
      size,
      modifiedMs,
      ImportPolicy.capText(bodyText),
    ];
    if (existingByPath.isEmpty) {
      db.execute(
        '''
        INSERT INTO documents(
          content_hash, path, name, ext, size, modified_ms, body_text
        ) VALUES (?, ?, ?, ?, ?, ?, ?)
        ''',
        [contentHash, path, ...values.skip(1)],
      );
    } else {
      final id = existingByPath.first['id'] as int;
      db.execute(
        'DELETE FROM document_embeddings WHERE document_id = ?',
        [id],
      );
      db.execute(
        '''
        UPDATE documents
        SET content_hash = ?, name = ?, ext = ?, size = ?,
            modified_ms = ?, body_text = ?
        WHERE id = ?
        ''',
        [...values, id],
      );
    }
    final rows = db.select(
      'SELECT * FROM documents WHERE content_hash = ? LIMIT 1',
      [contentHash],
    );
    if (rows.isEmpty) {
      throw StateError('The document was not stored.');
    }
    return DocumentModel.fromRow(rows.first);
  }

  void storeEmbedding({
    required int documentId,
    required String modelVersion,
    required Float32List vector,
  }) {
    if (vector.length != LocalEmbeddingService.dimensions) {
      throw ArgumentError.value(
        vector.length,
        'vector.length',
        'Expected ${LocalEmbeddingService.dimensions} values.',
      );
    }
    final bytes = Uint8List(vector.length * 4);
    final data = ByteData.sublistView(bytes);
    for (var index = 0; index < vector.length; index++) {
      data.setFloat32(index * 4, vector[index], Endian.little);
    }
    _database.execute(
      '''
      INSERT OR REPLACE INTO document_embeddings(document_id, model_version, vector)
      VALUES (?, ?, ?)
      ''',
      [documentId, modelVersion, bytes],
    );
  }

  bool hasEmbedding({
    required int documentId,
    required String modelVersion,
  }) {
    final rows = _database.select(
      '''
      SELECT 1 FROM document_embeddings
      WHERE document_id = ? AND model_version = ?
      LIMIT 1
      ''',
      [documentId, modelVersion],
    );
    return rows.isNotEmpty;
  }

  Future<List<DocumentModel>> getDocumentsMissingEmbeddings({
    required String modelVersion,
    required int afterId,
    int limit = 32,
  }) async {
    await open();
    if (limit < 1) return const [];
    final rows = _database.select(
      '''
      SELECT d.*
      FROM documents d
      LEFT JOIN document_embeddings e
        ON e.document_id = d.id AND e.model_version = ?
      WHERE e.document_id IS NULL AND d.id > ?
      ORDER BY d.id
      LIMIT ?
      ''',
      [modelVersion, afterId, limit],
    );
    return rows.map(DocumentModel.fromRow).toList();
  }

  Future<List<(DocumentModel, double)>> searchByEmbedding({
    required Float32List queryVector,
    required String modelVersion,
    List<String>? fileTypes,
    DateTime? dateFrom,
    DateTime? dateTo,
    int limit = 20,
  }) async {
    await open();
    if (queryVector.length != LocalEmbeddingService.dimensions || limit < 1) {
      return const [];
    }

    final conditions = <String>['e.model_version = ?'];
    final values = <Object?>[modelVersion];
    final normalizedTypes = (fileTypes ?? [])
        .map((type) => type.toLowerCase().replaceFirst('.', ''))
        .where(ImportPolicy.supportedExtensions.contains)
        .toSet()
        .toList();
    if (normalizedTypes.isNotEmpty) {
      conditions.add(
        'd.ext IN (${List.filled(normalizedTypes.length, '?').join(', ')})',
      );
      values.addAll(normalizedTypes);
    }
    if (dateFrom != null) {
      conditions.add('d.modified_ms >= ?');
      values.add(dateFrom.millisecondsSinceEpoch);
    }
    if (dateTo != null) {
      conditions.add('d.modified_ms < ?');
      values.add(
        DateTime(
          dateTo.year,
          dateTo.month,
          dateTo.day + 1,
        ).millisecondsSinceEpoch,
      );
    }

    final matches = <(DocumentModel, double)>[];
    var offset = 0;
    while (true) {
      final rows = _database.select(
        '''
        SELECT d.*, e.vector
        FROM document_embeddings e
        JOIN documents d ON d.id = e.document_id
        WHERE ${conditions.join(' AND ')}
        ORDER BY d.id
        LIMIT 512 OFFSET ?
        ''',
        [...values, offset],
      );
      if (rows.isEmpty) break;
      offset += rows.length;

      for (final row in rows) {
        final bytes = row['vector'] as Uint8List;
        if (bytes.length != LocalEmbeddingService.dimensions * 4) {
          throw StateError(
            'Stored embedding for document ${row['id']} has an invalid size.',
          );
        }
        final data = ByteData.sublistView(bytes);
        var score = 0.0;
        for (var index = 0; index < queryVector.length; index++) {
          score += queryVector[index] *
              data.getFloat32(index * 4, Endian.little);
        }
        matches.add((DocumentModel.fromRow(row), score));
      }
    }

    matches.sort((a, b) => b.$2.compareTo(a.$2));
    return matches.take(limit).toList();
  }

  Future<DocumentModel?> getDocument(int id) async {
    await open();
    final rows = _database.select(
      'SELECT * FROM documents WHERE id = ? LIMIT 1',
      [id],
    );
    return rows.isEmpty ? null : DocumentModel.fromRow(rows.first);
  }

  List<DocumentModel> search({
    required String query,
    List<String>? fileTypes,
    DateTime? dateFrom,
    DateTime? dateTo,
    int limit = 20,
  }) {
    final expression = ImportPolicy.ftsExpression(query);
    if (expression == null || limit < 1) return const [];

    final conditions = <String>['documents_fts MATCH ?'];
    final values = <Object?>[expression];
    final normalizedTypes = (fileTypes ?? [])
        .map((type) => type.toLowerCase().replaceFirst('.', ''))
        .where(ImportPolicy.supportedExtensions.contains)
        .toSet()
        .toList();
    if (normalizedTypes.isNotEmpty) {
      conditions.add(
        'd.ext IN (${List.filled(normalizedTypes.length, '?').join(', ')})',
      );
      values.addAll(normalizedTypes);
    }
    if (dateFrom != null) {
      conditions.add('d.modified_ms >= ?');
      values.add(dateFrom.millisecondsSinceEpoch);
    }
    if (dateTo != null) {
      final exclusiveEnd = DateTime(dateTo.year, dateTo.month, dateTo.day + 1);
      conditions.add('d.modified_ms < ?');
      values.add(exclusiveEnd.millisecondsSinceEpoch);
    }
    values.add(limit);

    final rows = _database.select('''
      SELECT d.*
      FROM documents_fts
      JOIN documents d ON d.id = documents_fts.rowid
      WHERE ${conditions.join(' AND ')}
      ORDER BY bm25(documents_fts)
      LIMIT ?
      ''', values);
    return rows.map(DocumentModel.fromRow).toList();
  }

  List<DocumentModel> getRecentDocuments({int limit = 50}) {
    final rows = _database.select(
      'SELECT * FROM documents ORDER BY modified_ms DESC LIMIT ?',
      [limit],
    );
    return rows.map(DocumentModel.fromRow).toList();
  }

  Future<List<DocumentModel>> getAllDocuments({
    String? query,
    List<String>? extensions,
    DateTime? dateFrom,
    DateTime? dateTo,
    int limit = 1000,
  }) async {
    await open();
    if (query != null && query.trim().isNotEmpty) {
      return search(
        query: query,
        fileTypes: extensions,
        dateFrom: dateFrom,
        dateTo: dateTo,
        limit: limit,
      );
    }

    final conditions = <String>[];
    final values = <Object?>[];
    final normalizedTypes = (extensions ?? [])
        .map((type) => type.toLowerCase().replaceFirst('.', ''))
        .where(ImportPolicy.supportedExtensions.contains)
        .toSet()
        .toList();
    if (normalizedTypes.isNotEmpty) {
      conditions.add(
        'ext IN (${List.filled(normalizedTypes.length, '?').join(', ')})',
      );
      values.addAll(normalizedTypes);
    }
    if (dateFrom != null) {
      conditions.add('modified_ms >= ?');
      values.add(dateFrom.millisecondsSinceEpoch);
    }
    if (dateTo != null) {
      conditions.add('modified_ms < ?');
      values.add(
        DateTime(
          dateTo.year,
          dateTo.month,
          dateTo.day + 1,
        ).millisecondsSinceEpoch,
      );
    }
    values.add(limit);
    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    final rows = _database.select(
      'SELECT * FROM documents $where ORDER BY modified_ms DESC LIMIT ?',
      values,
    );
    return rows.map(DocumentModel.fromRow).toList();
  }

  Future<int> getDocumentCount() async {
    await open();
    return _database
            .select('SELECT COUNT(*) AS count FROM documents')
            .first['count']
        as int;
  }

  List<String> deleteAllDocuments() {
    final paths = _database
        .select('SELECT path FROM documents')
        .map((row) => row['path'] as String)
        .toList();
    _database.execute('DELETE FROM documents');
    return paths;
  }

  void deleteDocument(int id) {
    _database.execute('DELETE FROM documents WHERE id = ?', [id]);
  }

  void close() {
    _db?.dispose();
    _db = null;
  }
}
