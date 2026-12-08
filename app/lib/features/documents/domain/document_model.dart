import 'package:sqlite3/sqlite3.dart';

class DocumentModel {
  const DocumentModel({
    required this.id,
    required this.contentHash,
    required this.path,
    required this.name,
    required this.ext,
    required this.size,
    required this.modifiedMs,
    required this.bodyText,
  });

  final int id;
  final String contentHash;
  final String path;
  final String name;
  final String ext;
  final int size;
  final int modifiedMs;
  final String bodyText;

  String get extension => ext;

  String get snippet => bodyText.length <= 280
      ? bodyText
      : '${bodyText.substring(0, 280).trimRight()}…';

  DateTime get modifiedAt => DateTime.fromMillisecondsSinceEpoch(modifiedMs);

  factory DocumentModel.fromRow(Row row) => DocumentModel(
    id: row['id'] as int,
    contentHash: row['content_hash'] as String,
    path: row['path'] as String,
    name: row['name'] as String,
    ext: row['ext'] as String,
    size: row['size'] as int,
    modifiedMs: row['modified_ms'] as int,
    bodyText: row['body_text'] as String,
  );
}
