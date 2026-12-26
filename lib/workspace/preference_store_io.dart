import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../platform/data_dir.dart';
import 'preference_store.dart';

/// `state/state.json` in the app's data folder
/// ([DataDirectory.stateFile]).
class FilePreferenceStore implements PreferenceStore {
  /// At [path] instead, e.g. under test.
  FilePreferenceStore([this.path, this.encodeAside = false]);

  final String? path;

  /// Encoded as UTF-8 JSON on another isolate (see [PreferenceStore.file]).
  final bool encodeAside;

  File get _file => File(path ?? DataDirectory.current.stateFile);

  /// Writes one after another: the last one written is the last one made.
  Future<void> _writing = Future.value();

  @override
  Future<Map<String, Object?>> read() async {
    try {
      final file = _file;
      if (!await file.exists()) return const {};
      final decoded = encodeAside
          ? await _decodeFileAside(file.path)
          : jsonDecode(await file.readAsString());
      return decoded is Map ? decoded.cast<String, Object?>() : const {};
    } on Object {
      return const {};
    }
  }

  /// Apart, so decoding a large drafts.json never stalls startup on the UI
  /// thread.
  static Future<Object?> _decodeFileAside(String path) =>
      Isolate.run(() => jsonDecode(File(path).readAsStringSync()));

  @override
  Future<void> write(Map<String, Object?> preferences) {
    final file = _file;
    // Copied for the other isolate now, as it is now.
    final bytes = encodeAside ? _encodeAside(preferences) : null;
    final text = bytes == null ? _encode(preferences) : null;
    // Its failure the write's, taken up below.
    unawaited(bytes?.then<void>((_) {}, onError: (_) {}));
    final result = _writing.then((_) async {
      await file.parent.create(recursive: true);
      if (bytes != null) {
        await writeBytesAtomically(file, await bytes);
      } else {
        await writeFileAtomically(file, text!);
      }
    });
    // The caller learns of a failure; the next write is tried still.
    _writing = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Apart, for the closure sent to hold nothing else of [write]'s.
  static Future<List<int>> _encodeAside(Map<String, Object?> preferences) =>
      Isolate.run(() => utf8.encode(_encode(preferences)));

  static String _encode(Map<String, Object?> preferences) =>
      const JsonEncoder.withIndent('  ').convert(preferences);
}
