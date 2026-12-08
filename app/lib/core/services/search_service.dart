import 'dart:io';

import 'package:docfinder/core/services/database_service.dart';
import 'package:docfinder/core/services/local_backend_service.dart';
import 'package:docfinder/core/services/local_embedding_service.dart';
import 'package:docfinder/features/documents/domain/document_model.dart';
import 'package:docfinder/features/documents/domain/import_policy.dart';

class SearchService {
  static final SearchService _instance = SearchService._internal();
  factory SearchService() => _instance;
  SearchService._internal();

  final DatabaseService _db = DatabaseService();
  final LocalBackendService _backendService = LocalBackendService();
  final LocalEmbeddingService _embeddingService = LocalEmbeddingService();

  Future<SearchResult> search({
    required String query,
    List<String>? fileTypes,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    var keywords = ImportPolicy.queryTerms(query);
    var searchFileTypes = fileTypes;
    var searchDateFrom = dateFrom;
    var searchDateTo = dateTo;
    String? warning;

    if (query.trim().isNotEmpty && Platform.isAndroid) {
      try {
        final parsed = await _backendService.parseQuery(query);
        keywords = parsed.keywords;
        searchFileTypes ??= parsed.fileTypes;
        searchDateFrom ??= parsed.dateFrom;
        searchDateTo ??= parsed.dateTo;
      } on LocalBackendException catch (error) {
        warning =
            'FastAPI query parsing is unavailable; using local keyword search. '
            '$error';
      }
    }

    final keywordFiles = keywords.isEmpty && query.trim().isNotEmpty
        ? const <DocumentModel>[]
        : await _db.getAllDocuments(
            query: keywords.join(' '),
            extensions: searchFileTypes,
            dateFrom: searchDateFrom,
            dateTo: searchDateTo,
            limit: 20,
          );
    final rankedFiles = <int, RankedFile>{};

    if (query.trim().isNotEmpty && Platform.isAndroid) {
      try {
        await _backfillEmbeddings();
        final queryVector = await _embeddingService.embed(query);
        final semanticFiles = await _db.searchByEmbedding(
          queryVector: queryVector,
          modelVersion: LocalEmbeddingService.modelVersion,
          fileTypes: searchFileTypes,
          dateFrom: searchDateFrom,
          dateTo: searchDateTo,
          limit: 20,
        );
        for (final (file, score) in semanticFiles) {
          rankedFiles[file.id] = RankedFile(file: file, semanticScore: score);
        }
      } on Exception catch (error) {
        warning ??=
            'AI search is unavailable; showing keyword matches instead. $error';
      } on StateError catch (error) {
        warning ??=
            'AI search is unavailable; showing keyword matches instead. $error';
      } on ArgumentError catch (error) {
        warning ??=
            'AI search is unavailable; showing keyword matches instead. $error';
      }
    }

    for (final file in keywordFiles) {
      rankedFiles.putIfAbsent(file.id, () => RankedFile(file: file));
    }
    final parsedQuery = ParsedSearchQuery(
      keywords: keywords,
      fileTypes: searchFileTypes ?? const [],
      dateFrom: searchDateFrom,
      dateTo: searchDateTo,
    );

    return SearchResult(
      parsedQuery: parsedQuery,
      rankedResults: rankedFiles.values.toList(),
      warning: warning,
    );
  }

  Future<void> _backfillEmbeddings() async {
    var afterId = 0;
    while (true) {
      final documents = await _db.getDocumentsMissingEmbeddings(
        modelVersion: LocalEmbeddingService.modelVersion,
        afterId: afterId,
      );
      if (documents.isEmpty) return;

      for (final document in documents) {
        final vector = await _embeddingService.embed(
          '${document.name}\n${document.bodyText}',
        );
        _db.storeEmbedding(
          documentId: document.id,
          modelVersion: LocalEmbeddingService.modelVersion,
          vector: vector,
        );
      }
      afterId = documents.last.id;
    }
  }

  Future<List<DocumentModel>> getRecentDocuments({int limit = 10}) =>
      _db.getAllDocuments(limit: limit);

  Future<int> getDocumentCount() => _db.getDocumentCount();

  Future<void> dispose() async {
    _db.close();
    await _embeddingService.dispose();
    _backendService.dispose();
  }
}

class SearchResult {
  final ParsedSearchQuery parsedQuery;
  final List<RankedFile> rankedResults;
  final String? warning;

  SearchResult({
    required this.parsedQuery,
    required this.rankedResults,
    this.warning,
  });

  List<String> get keywords => parsedQuery.keywords;
  List<String> get fileTypes => parsedQuery.fileTypes;
  DateTime? get dateFrom => parsedQuery.dateFrom;
  DateTime? get dateTo => parsedQuery.dateTo;
}

class ParsedSearchQuery {
  final List<String> keywords;
  final List<String> fileTypes;
  final DateTime? dateFrom;
  final DateTime? dateTo;

  const ParsedSearchQuery({
    required this.keywords,
    required this.fileTypes,
    required this.dateFrom,
    required this.dateTo,
  });
}

class RankedFile {
  final DocumentModel file;
  final double? semanticScore;

  RankedFile({required this.file, this.semanticScore});
}
