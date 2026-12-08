import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class LocalBackendService {
  static const MethodChannel _channel = MethodChannel(
    'com.example.docfinder/backend',
  );
  static final LocalBackendService _instance = LocalBackendService._();
  factory LocalBackendService() => _instance;
  LocalBackendService._();

  final http.Client _client = http.Client();

  Future<BackendParsedQuery> parseQuery(String query) async {
    try {
      final port = await _channel.invokeMethod<int>('startLocalBackend');
      if (port == null || port < 1 || port > 65535) {
        throw const LocalBackendException(
          'The local FastAPI service returned an invalid port.',
        );
      }

      final response = await _client
          .post(
            Uri(
              scheme: 'http',
              host: '127.0.0.1',
              port: port,
              path: '/search/parse',
            ),
            headers: const {'content-type': 'application/json'},
            body: jsonEncode({
              'query': query,
              'today': DateTime.now().toIso8601String().substring(0, 10),
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != HttpStatus.ok) {
        throw LocalBackendException(
          'The local FastAPI query parser returned '
          'HTTP ${response.statusCode}.',
        );
      }

      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid FastAPI response.');
      }
      final keywords = decoded['keywords'];
      final fileTypes = decoded['file_types'];
      if (keywords is! List || fileTypes is! List) {
        throw const FormatException('Invalid FastAPI search-query fields.');
      }

      return BackendParsedQuery(
        keywords: keywords.whereType<String>().toList(),
        fileTypes: fileTypes.whereType<String>().toList(),
        dateFrom: _parseDate(decoded['date_from']),
        dateTo: _parseDate(decoded['date_to']),
        llmUsed: decoded['llm_used'] == true,
      );
    } on LocalBackendException {
      rethrow;
    } on PlatformException catch (error) {
      throw LocalBackendException(
        'Could not start the on-device FastAPI service: ${error.message}',
      );
    } on MissingPluginException catch (error) {
      throw LocalBackendException(
        'The on-device FastAPI bridge is unavailable: $error',
      );
    } on SocketException catch (error) {
      throw LocalBackendException(
        'Could not connect to the on-device FastAPI service: ${error.message}',
      );
    } on http.ClientException catch (error) {
      throw LocalBackendException(
        'The on-device FastAPI request failed: ${error.message}',
      );
    } on TimeoutException {
      throw const LocalBackendException(
        'The on-device FastAPI service timed out.',
      );
    } on FormatException catch (error) {
      throw LocalBackendException(
        'The on-device FastAPI response was invalid: ${error.message}',
      );
    }
  }

  DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    if (value is! String) {
      throw const FormatException('Search dates must be ISO strings.');
    }
    return DateTime.parse(value);
  }

  void dispose() {
    _client.close();
  }
}

class BackendParsedQuery {
  const BackendParsedQuery({
    required this.keywords,
    required this.fileTypes,
    required this.dateFrom,
    required this.dateTo,
    required this.llmUsed,
  });

  final List<String> keywords;
  final List<String> fileTypes;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final bool llmUsed;
}

class LocalBackendException implements Exception {
  const LocalBackendException(this.message);

  final String message;

  @override
  String toString() => message;
}
