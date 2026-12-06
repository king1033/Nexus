import 'dart:convert';

import 'package:crypto/crypto.dart';

/// ACP and the planner log usually do not share a tool ID. Match only when
/// both show the same tool and complete arguments, not on the title or path.
String? agySubagentToolKey(String name, Map args, {bool disk = false}) {
  if (name.isEmpty || args.isEmpty || args.length > 64) return null;
  final keys = args.keys.whereType<String>().toList()..sort();
  final normalized = <String, Object?>{};
  for (final key in keys) {
    if (key == 'toolSummary') continue;
    final raw = args[key];
    var value = raw;
    if (disk && raw is String && raw.startsWith('"')) {
      try {
        value = jsonDecode(raw);
      } on FormatException {
        return null;
      }
    }
    if (value is! String && value is! num && value is! bool && value != null) {
      return null; // No match with uncertain argument normalization.
    }
    normalized[key] = value;
  }
  if (normalized.isEmpty) return null;
  final encoded = jsonEncode([name, normalized]);
  if (encoded.length > 64 * 1024) return null;
  return sha256.convert(utf8.encode(encoded)).toString();
}
