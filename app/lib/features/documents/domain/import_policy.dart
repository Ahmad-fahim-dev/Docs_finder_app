abstract final class ImportPolicy {
  static const int maxFileBytes = 20 * 1024 * 1024;
  static const int maxTotalBytesPerScan = 512 * 1024 * 1024;
  static const int maxFilesPerScan = 500;
  static const int maxEntriesPerScan = 10000;
  static const int maxFolderDepth = 20;
  static const int maxTextCharacters = 100000;
  static const int maxPdfPages = 100;

  static const Set<String> supportedExtensions = {
    'pdf',
    'doc',
    'docx',
    'docm',
    'dot',
    'dotx',
    'xls',
    'xlsx',
    'xlsm',
    'xlt',
    'xltx',
    'ppt',
    'pptx',
    'pptm',
    'pot',
    'potx',
    'txt',
    'text',
    'md',
    'markdown',
    'csv',
    'tsv',
    'rtf',
    'odt',
    'ods',
    'odp',
    'html',
    'htm',
    'xml',
    'json',
    'jsonl',
    'yaml',
    'yml',
    'ini',
    'conf',
    'properties',
    'eml',
    'sql',
    'log',
  };

  static String extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    return dot <= 0 || dot == name.length - 1
        ? ''
        : name.substring(dot + 1).toLowerCase();
  }

  static bool supportsName(String name) =>
      supportedExtensions.contains(extensionOf(name));

  static bool acceptsSize(int size) => size > 0 && size <= maxFileBytes;

  static String capText(String text) => text.length <= maxTextCharacters
      ? text
      : text.substring(0, maxTextCharacters);

  static bool isSha256(String value) =>
      RegExp(r'^[a-f0-9]{64}$').hasMatch(value);

  static List<String> queryTerms(String query) {
    final seen = <String>{};
    for (final match in RegExp(
      r'[a-z0-9]{2,}',
    ).allMatches(query.toLowerCase())) {
      final term = match.group(0)!;
      if (!const {'and', 'or', 'not'}.contains(term)) {
        seen.add(term);
      }
    }
    return seen.toList();
  }

  static String? ftsExpression(String query) {
    final terms = queryTerms(query);
    if (terms.isEmpty) return null;
    return terms.map((term) => '"$term"*').join(' OR ');
  }
}
