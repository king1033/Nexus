import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'agy_compact_log.dart';

final _source = RegExp(r'^\[\d+\]\s*\[([^\]]+)\]\((https?://[^\s)]+)\)$');

/// Maps ACP's trailing Markdown citations to the existing WebSearch format.
String? _searchSources(String text) {
  final lines = const LineSplitter().convert(text);
  final links = <Map<String, String>>[];
  var length = 0;
  for (final line in lines.reversed) {
    final value = line.trim();
    if (value.isEmpty ||
        (links.isEmpty &&
            value.startsWith('Note: Source URLs are HTTP redirects'))) {
      continue;
    }
    final match = _source.firstMatch(value);
    if (match == null) break;
    final url = match.group(2)!;
    final uri = Uri.tryParse(url);
    final title = match.group(1)!.trim();
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) continue;
    final link = {'title': title, 'url': url};
    length += jsonEncode(link).length + 1;
    if (length > 12000) break;
    links.add(link);
  }
  return links.isEmpty ? null : 'Links: ${jsonEncode(links.reversed.toList())}';
}

Future<({int step, String sources})?> readAgySearchSources(
  AgyCompactLog log,
  String query,
  Set<int> consumed,
) => Isolate.run(() => _read(log, query, consumed));

({int step, String sources})? _read(
  AgyCompactLog log,
  String query,
  Set<int> consumed,
) {
  final header = 'The search for "$query" returned the following summary:';
  ({int step, String sources})? result;
  for (final line in log.appendedLines()) {
    try {
      if (jsonDecode(line)
          case {
                'type': 'GENERIC',
                'status': 'DONE',
                'step_index': final int step,
                'content': final String content,
              } &&
              final Map<Object?, Object?> row
          when step >= 0 &&
              !consumed.contains(step) &&
              _hasHeader(content, header)) {
        if (result != null) return null;
        final truncated = row['truncated_fields'];
        final full = truncated is List && truncated.contains('content')
            ? _readStep(log.stepOutput(step), header)
            : null;
        final sources = _searchSources(full ?? content);
        if (sources != null) result = (step: step, sources: sources);
      }
    } on FormatException {
      // Ignore incomplete or malformed records.
    }
  }
  return result;
}

bool _hasHeader(String text, String header) {
  for (final line in const LineSplitter().convert(text)) {
    final value = line.trim();
    if (value.isEmpty ||
        value.startsWith('Created At: ') ||
        value.startsWith('Completed At: ')) {
      continue;
    }
    return value == header;
  }
  return false;
}

String? _readStep(File? file, String header) {
  if (file == null) return null;
  const limit = 128 * 1024;
  try {
    final input = file.openSync();
    try {
      final bytes = input.readSync(limit + 1);
      if (bytes.length > limit) return null;
      final text = utf8.decode(bytes);
      return _hasHeader(text, header) ? text : null;
    } finally {
      input.closeSync();
    }
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
}
