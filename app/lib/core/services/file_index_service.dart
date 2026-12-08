import 'package:docfinder/core/services/database_service.dart';
import 'package:docfinder/features/documents/domain/document_model.dart';

class FileIndexService {
  static final FileIndexService _instance = FileIndexService._internal();
  factory FileIndexService() => _instance;
  FileIndexService._internal();

  final DatabaseService _db = DatabaseService();

  Future<List<DocumentModel>> getAllFiles() async {
    return await _db.getAllDocuments();
  }

  Future<List<DocumentModel>> searchLocal({
    List<String>? keywords,
    List<String>? fileTypes,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    String? query;
    if (keywords != null && keywords.isNotEmpty) {
      query = keywords.join(' ');
    }

    return await _db.getAllDocuments(
      query: query,
      extensions: fileTypes,
      dateFrom: dateFrom,
      dateTo: dateTo,
    );
  }

  Future<DocumentModel?> getFileById(int id) async {
    return await _db.getDocument(id);
  }

  Future<int> getFileCount() async {
    return await _db.getDocumentCount();
  }
}
