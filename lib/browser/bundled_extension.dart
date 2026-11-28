import 'dart:io';

import 'package:path/path.dart' as p;

/// The unpacked extension installed beside the Nexus executable.
abstract final class BundledExtension {
  static String? find({String? executable}) {
    final folder = p.join(
      p.dirname(executable ?? Platform.resolvedExecutable),
      'browser_extension',
    );
    return File(p.join(folder, 'manifest.json')).existsSync() ? folder : null;
  }
}
