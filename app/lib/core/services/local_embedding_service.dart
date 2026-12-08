import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dart_bert_tokenizer/dart_bert_tokenizer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

class LocalEmbeddingService {
  static const int dimensions = 384;
  static const int _maxSequenceLength = 512;
  static const int _maxInputCharacters = 4096;
  static const String modelVersion = 'bge-small-en-v1.5-qdrant-aa8f8b0';
  static const String _modelAsset = 'assets/models/bge/model_optimized.onnx';
  static const String _tokenizerAsset = 'assets/models/bge/tokenizer.json';

  static final LocalEmbeddingService _instance = LocalEmbeddingService._();
  factory LocalEmbeddingService() => _instance;
  LocalEmbeddingService._();

  WordPieceTokenizer? _tokenizer;
  OrtSession? _session;
  Future<void>? _initialization;

  Future<Float32List> embed(String text) async {
    await _ensureInitialized();
    final tokenizer = _tokenizer!;
    final session = _session!;
    final boundedText = text.length <= _maxInputCharacters
        ? text
        : text.substring(0, _maxInputCharacters);
    final encoding = tokenizer.encode(
      boundedText.trim().isEmpty ? ' ' : boundedText,
    );
    final tokenCount = math.min(encoding.ids.length, _maxSequenceLength);
    final ids = Int64List(tokenCount);
    final attentionMask = Int64List(tokenCount);
    final tokenTypeIds = Int64List(tokenCount);

    for (var index = 0; index < tokenCount; index++) {
      ids[index] = encoding.ids[index];
      attentionMask[index] = encoding.attentionMask[index];
      tokenTypeIds[index] = encoding.typeIds[index];
    }
    if (encoding.ids.length > _maxSequenceLength) {
      ids[tokenCount - 1] = 102;
      attentionMask[tokenCount - 1] = 1;
      tokenTypeIds[tokenCount - 1] = 0;
    }

    final inputNames = session.inputNames.toSet();
    if (!inputNames.contains('input_ids') ||
        !inputNames.contains('attention_mask')) {
      throw StateError(
        'The bundled embedding model has an unsupported input signature: '
        '${session.inputNames.join(', ')}',
      );
    }

    final inputs = <String, OrtValue>{};
    Map<String, OrtValue>? outputs;
    try {
      inputs['input_ids'] = await OrtValue.fromList(ids, [1, tokenCount]);
      inputs['attention_mask'] = await OrtValue.fromList(attentionMask, [
        1,
        tokenCount,
      ]);
      if (inputNames.contains('token_type_ids')) {
        inputs['token_type_ids'] = await OrtValue.fromList(tokenTypeIds, [
          1,
          tokenCount,
        ]);
      }

      outputs = await session.run(inputs);
      if (outputs.isEmpty) {
        throw StateError('The embedding model returned no output tensors.');
      }
      final output = await outputs.values.first.asFlattenedList();
      if (output.length < tokenCount * dimensions) {
        throw StateError(
          'The embedding model returned an invalid output shape.',
        );
      }

      final vector = Float32List(dimensions);
      var squaredNorm = 0.0;
      for (var index = 0; index < dimensions; index++) {
        final value = (output[index] as num).toDouble();
        vector[index] = value;
        squaredNorm += value * value;
      }
      final norm = math.sqrt(squaredNorm);
      if (norm > 0) {
        for (var index = 0; index < dimensions; index++) {
          vector[index] /= norm;
        }
      }
      return vector;
    } finally {
      for (final value in inputs.values) {
        await value.dispose();
      }
      if (outputs != null) {
        for (final value in outputs.values) {
          await value.dispose();
        }
      }
    }
  }

  Future<void> _ensureInitialized() async {
    final initializing = _initialization;
    if (initializing != null) {
      await initializing;
      return;
    }

    final future = _initialize();
    _initialization = future;
    try {
      await future;
    } on Object {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initialize() async {
    final tokenizerJson = await rootBundle.loadString(_tokenizerAsset);
    final tokenizer = WordPieceTokenizer.fromTokenizerJsonString(tokenizerJson);
    final session = await OnnxRuntime().createSessionFromAsset(
      _modelAsset,
      options: OrtSessionOptions(intraOpNumThreads: 2, interOpNumThreads: 1),
    );
    _tokenizer = tokenizer;
    _session = session;
  }

  Future<void> dispose() async {
    final initializing = _initialization;
    if (initializing != null) await initializing;
    final session = _session;
    _session = null;
    _tokenizer = null;
    _initialization = null;
    if (session != null) await session.close();
  }
}
