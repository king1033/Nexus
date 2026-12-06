import 'dart:io';

import 'package:path/path.dart' as p;

import '../../protocol.dart' show nexusServerBuildRoot;

const _markerName = '.nexus-build-v1';
const _lockName = '.retention-lock';
const _rollbackBuilds = 2;
final _binaryName = Platform.isWindows
    ? 'baocode-server.exe'
    : 'baocode-server';
final _invalidBuildName = RegExp(r'[^A-Za-z0-9._-]');

/// An executable installed under the user's Nexus-only build root.
class ServerBuilds {
  ServerBuilds._(this._root, this._current);

  static Future<ServerBuilds?> forExecutable(
    String? executable,
    String? home,
  ) async {
    if (executable == null || home == null || home.isEmpty) return null;
    final path = p.normalize(p.absolute(executable));
    final current = p.dirname(path);
    final root = p.dirname(current);
    if (!p.equals(p.basename(path), _binaryName) ||
        !p.equals(p.basename(root), nexusServerBuildRoot)) {
      return null;
    }
    final canonicalHome = await Directory(home).resolveSymbolicLinks();
    if (!p.equals(root, p.join(canonicalHome, nexusServerBuildRoot))) {
      return null;
    }
    final builds = ServerBuilds._(root, current);
    await builds._checkInstall();
    return builds;
  }

  final String _root;
  final String _current;

  File get _lock => File(p.join(_root, _lockName));

  /// Held until the process exits. All scoped invocations, including a daemon
  /// or terminal helper, take a shared lock before using their executable.
  Future<RandomAccessFile> lease() async {
    await _ensureEmptyFile(_lock);
    final lock = await _openLock(FileLock.blockingShared);
    try {
      // The executable may have started just before a prune took the lock.
      await _checkInstall();
      final files = await Directory(_current).list(followLinks: false).toList();
      if (files.length == 1 &&
          p.equals(p.basename(files.single.path), _binaryName)) {
        await _ensureEmptyFile(File(p.join(_current, _markerName)));
      }
      return lock;
    } catch (_) {
      await lock.close();
      rethrow;
    }
  }

  /// Prints a read-only plan by default. Apply replans under an exclusive lock
  /// and refuses to run while any scoped Nexus server process holds a lease.
  Future<void> prune({
    required bool apply,
    required void Function(String) report,
  }) async {
    final lock = apply ? await _openLock(FileLock.exclusive) : null;
    try {
      await _checkInstall();
      if (await _ownedBuild(Directory(_current)) == null) {
        throw FileSystemException(
          'Current executable is not a registered Nexus build',
          _current,
        );
      }
      final builds = <({Directory directory, DateTime modified})>[];
      await for (final entry in Directory(_root).list(followLinks: false)) {
        if (entry is! Directory || p.equals(entry.path, _current)) continue;
        final modified = await _ownedBuild(entry);
        if (modified != null) {
          builds.add((directory: entry, modified: modified));
        }
      }
      builds.sort((a, b) {
        final byTime = b.modified.compareTo(a.modified);
        return byTime != 0
            ? byTime
            : b.directory.path.compareTo(a.directory.path);
      });
      report('Keep current: $_current');
      for (final build in builds.take(_rollbackBuilds)) {
        report('Keep rollback: ${build.directory.path}');
      }
      for (final build in builds.skip(_rollbackBuilds)) {
        final directory = build.directory;
        if (!apply) {
          report('Would remove: ${directory.path}');
          continue;
        }
        // Recheck before unlinking. Never recursively delete unknown contents.
        await _checkInstall();
        if (await _ownedBuild(directory) != build.modified) {
          throw FileSystemException(
            'Build changed during pruning',
            directory.path,
          );
        }
        await File(p.join(directory.path, _binaryName)).delete();
        await File(p.join(directory.path, _markerName)).delete();
        await directory.delete();
        report('Removed: ${directory.path}');
      }
    } finally {
      await lock?.close();
    }
  }

  Future<RandomAccessFile> _openLock(FileLock mode) async {
    if (!await _isEmptyFile(_lock)) {
      throw FileSystemException(
        'Nexus build lock is missing or invalid',
        _lock.path,
      );
    }
    final lock = await _lock.open(mode: FileMode.append);
    try {
      await lock.lock(mode);
      return lock;
    } on FileSystemException {
      await lock.close();
      throw FileSystemException(
        'Cannot lock Nexus builds; close running Nexus sessions and retry',
        _lock.path,
      );
    }
  }

  Future<void> _checkInstall() async {
    if (!await _isPlainEntity(
          Directory(_root),
          FileSystemEntityType.directory,
        ) ||
        !await _isPlainEntity(
          Directory(_current),
          FileSystemEntityType.directory,
        ) ||
        !await _isPlainEntity(
          File(p.join(_current, _binaryName)),
          FileSystemEntityType.file,
        )) {
      throw FileSystemException('Invalid Nexus build path', _current);
    }
  }
}

Future<DateTime?> _ownedBuild(Directory directory) async {
  final name = p.basename(directory.path);
  if (_invalidBuildName.hasMatch(name)) return null;
  try {
    if (!await _isPlainEntity(directory, FileSystemEntityType.directory)) {
      return null;
    }
    final entries = await directory.list(followLinks: false).toList();
    if (entries.length != 2 || entries.any((entry) => entry is! File)) {
      return null;
    }
    final binary = File(p.join(directory.path, _binaryName));
    if (!await _isPlainEntity(binary, FileSystemEntityType.file) ||
        !await _isEmptyFile(File(p.join(directory.path, _markerName)))) {
      return null;
    }
    final stat = await binary.stat();
    return stat.type == FileSystemEntityType.file ? stat.modified : null;
  } on FileSystemException {
    // A build finishing upload or an unreadable directory is not a candidate.
    return null;
  }
}

Future<bool> _isPlainEntity(
  FileSystemEntity entity,
  FileSystemEntityType type,
) async =>
    await FileSystemEntity.type(entity.path, followLinks: false) == type &&
    p.equals(await entity.resolveSymbolicLinks(), entity.path);

Future<bool> _isEmptyFile(File file) async =>
    await _isPlainEntity(file, FileSystemEntityType.file) &&
    await file.length() == 0;

Future<void> _ensureEmptyFile(File file) async {
  if (await FileSystemEntity.type(file.path, followLinks: false) ==
      FileSystemEntityType.notFound) {
    try {
      await file.create(exclusive: true);
    } on FileSystemException {
      // Concurrent startup may have already created it; validate below.
    }
  }
  if (!await _isEmptyFile(file)) {
    throw FileSystemException(
      'Missing or invalid Nexus build metadata',
      file.path,
    );
  }
}
