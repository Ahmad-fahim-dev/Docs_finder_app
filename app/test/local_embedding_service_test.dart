import 'dart:io';
import 'dart:math' as math;

import 'package:dart_bert_tokenizer/dart_bert_tokenizer.dart';
import 'package:docfinder/core/services/local_embedding_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled BGE tokenizer matches the expected BERT token ids', () async {
    final tokenizerJson = await rootBundle.loadString(
      'assets/models/bge/tokenizer.json',
    );
    final tokenizer = WordPieceTokenizer.fromTokenizerJsonString(tokenizerJson);
    final encoding = tokenizer.encode('Hello world');

    expect(encoding.ids, [101, 7592, 2088, 102]);
    expect(encoding.attentionMask, [1, 1, 1, 1]);
  });

  test('runs the bundled model and returns a unit-length vector on Android', () async {
    if (!Platform.isAndroid) return;

    final service = LocalEmbeddingService();
    final vector = await service.embed('a document about monthly expenses');
    final norm = math.sqrt(vector.fold<double>(0, (sum, value) {
      return sum + value * value;
    }));

    expect(vector, hasLength(LocalEmbeddingService.dimensions));
    expect(norm, closeTo(1, 0.0001));
    await service.dispose();
  });
}
