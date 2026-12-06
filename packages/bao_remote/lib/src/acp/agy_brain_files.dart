import 'dart:io';

import 'package:path/path.dart' as p;

/// Resolve both paths before reading so roster entries and links cannot
/// direct the history reader outside Antigravity's host-local brain directory.
File? resolveAgyBrainFile(String brainDir, String path) {
  try {
    final root = Directory(brainDir).resolveSymbolicLinksSync();
    final resolved = File(path).resolveSymbolicLinksSync();
    if (p.isWithin(root, resolved) &&
        FileSystemEntity.typeSync(resolved) == FileSystemEntityType.file) {
      return File(resolved);
    }
  } on FileSystemException {
    // Not written yet, disappeared, or inaccessible.
  }
  return null;
}

/// For task and ordinary subagent logs, do not follow a redirect to even
/// another session within the same brain directory.
File? resolveCanonicalAgyBrainFile(String brainDir, List<String> components) {
  try {
    final root = Directory(brainDir).resolveSymbolicLinksSync();
    final expected = p.joinAll([root, ...components]);
    final path = File(expected).resolveSymbolicLinksSync();
    if (p.isWithin(root, path) &&
        p.equals(path, expected) &&
        FileSystemEntity.typeSync(path, followLinks: false) ==
            FileSystemEntityType.file) {
      return File(path);
    }
  } on FileSystemException {
    // Not yet available.
  }
  return null;
}
