import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../update/version.dart';

part 'event_log_windows.dart';

/// What the app went through, one line each, in `logs/events.log`
/// (`DataDirectory.logsDir`), beside [ErrorLog]'s errors.log: its windows
/// and views, coming to the front and going, the color theme, the stash's
/// panel. A release build fails silently at times — a window that draws
/// nothing, with no error — and what led to it is then read here, in the
/// diagnostics a user uploads (Settings → Updates).
///
/// Only what happened, never what the user wrote: no text, no titles.
///
/// A run's first line names the app's version and the system; its last,
/// how it ended ([appExit]: quit, a signal, the session's end, a crash the
/// native side caught). A run that ended without one was killed (as
/// `kill -9` does, or the system for memory) or crashed past the native
/// side, or the machine went down: the next run says so as it starts,
/// with the crash report the system kept of it, if any ([crashSince]).
///
/// Past [maxBytes], the file becomes `events.1.log` and a new one starts,
/// so the latest events are always kept.
///
/// The append handle stays open between events so opening the file and
/// flushing it to disk do not stall the UI on every write. [flush] makes
/// pending writes durable at exit.
class EventLog {
  EventLog(
    this.directory, {
    this.maxBytes = 1024 * 1024,
    this.crashSince,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// The app's, once `main` has made it; none under test.
  static EventLog? current;

  /// The folder of the log files.
  final String directory;

  final int maxBytes;

  /// The crash report the system kept of the app since a time (the run
  /// before's last event), in a line; null when none.
  final String? Function(DateTime since)? crashSince;

  final DateTime Function() _clock;

  /// The category of a run's last line: how it ended. The native side
  /// writes it too (windows/runner/log_folder.h, packages/bao_sampler's
  /// crash handler), in the same form.
  static const exitCategory = 'exit';

  /// How much of the file's end is read for how the run before ended.
  static const _tailBytes = 64 * 1024;

  String get path => p.join(directory, 'events.log');

  /// The file before it, moved aside.
  String get previousPath => p.join(directory, 'events.1.log');

  bool _started = false;
  int _size = 0;
  RandomAccessFile? _file;
  _WindowsEventFile? _windowsFile;

  /// Writes [message] under [category] (`window`, `theme`…), timed.
  void record(String category, String message) {
    try {
      final line = '${_clock().toIso8601String()} [$category] $message\n';
      if (!_started) {
        _start();
        _started = true;
      }
      _append(line);
    } catch (_) {
      // The log is no reason to fail: a disk full, a folder gone.
    }
  }

  /// Flushes the current file to disk, if it is open.
  void flush() {
    try {
      _windowsFile?.flush();
      _file?.flushSync();
    } catch (_) {
      // The log may no longer be writable.
    }
  }

  /// Flushes and releases the handle. The next event opens it again.
  void close() {
    flush();
    _dropFile();
  }

  void _dropFile() {
    final file = _file;
    final windowsFile = _windowsFile;
    _file = null;
    _windowsFile = null;
    try {
      windowsFile?.close();
      file?.closeSync();
    } catch (_) {
      // The handle may no longer be valid.
    }
  }

  void _start() {
    Directory(directory).createSync(recursive: true);
    final file = File(path);
    _size = file.existsSync() ? file.lengthSync() : 0;
    final before = _runBefore(file);
    _append(
      '--- BaoCode $appVersionString · ${Platform.operatingSystem} '
      '${Platform.operatingSystemVersion} · pid $pid ---\n'
      '${before == null ? '' : _unannounced(before)}',
    );
  }

  void _append(String text) {
    final bytes = utf8.encode(text);
    try {
      if (Platform.isWindows) {
        // The runner may have appended since our previous write.
        _size = (_windowsFile ??= _WindowsEventFile(path)).length;
        _rollIfFull(bytes.length);
        (_windowsFile ??= _WindowsEventFile(path)).append(bytes);
      } else {
        _rollIfFull(bytes.length);
        (_file ??= File(
          path,
        ).openSync(mode: FileMode.append)).writeFromSync(bytes);
      }
    } catch (_) {
      // Release a broken handle so the next event can reopen the file.
      _dropFile();
      rethrow;
    }
    _size += bytes.length;
  }

  /// The run before's, from the end of [file], if it ended without a word:
  /// its pid (when its first line is in what is read) and its last event's
  /// time.
  ({String? pid, DateTime? last})? _runBefore(File file) {
    const splitter = LineSplitter();
    var lines = splitter.convert(_readTail(file, _size, _tailBytes));
    var first = lines.lastIndexWhere((line) => line.startsWith('--- '));
    if (first < 0 && _size < _tailBytes) {
      // The current run can straddle a rotation, including a native exit
      // appended just before the rename. Stop at the latest run header.
      final previous = File(previousPath);
      if (previous.existsSync()) {
        lines = [
          ...splitter.convert(
            _readTail(previous, previous.lengthSync(), _tailBytes - _size),
          ),
          ...lines,
        ];
        first = lines.lastIndexWhere((line) => line.startsWith('--- '));
      }
    }
    if (lines.isEmpty) return null;
    final run = lines.skip(max(0, first));
    if (run.any((line) => line.contains(' [$exitCategory] '))) return null;
    final pid = first < 0
        ? null
        : RegExp(r'· pid (\d+) ---').firstMatch(lines[first])?.group(1);
    DateTime? last;
    for (final line in run.toList().reversed) {
      final space = line.indexOf(' ');
      last = DateTime.tryParse(space < 0 ? line : line.substring(0, space));
      if (last != null) break;
    }
    return (pid: pid, last: last);
  }

  String _readTail(File file, int size, int limit) {
    if (size == 0) return '';
    final handle = file.openSync();
    try {
      final length = min(size, limit);
      handle.setPositionSync(size - length);
      return utf8.decode(handle.readSync(length), allowMalformed: true);
    } finally {
      handle.closeSync();
    }
  }

  String _unannounced(({String? pid, DateTime? last}) run) {
    final crash = switch (run.last) {
      final last? => _crashReport(last),
      null => null,
    };
    return '${_clock().toIso8601String()} [app] the run before'
        '${run.pid == null ? '' : ' (pid ${run.pid})'} ended without saying '
        'how${run.last == null ? '' : ', after ${run.last!.toIso8601String()}'}: '
        '${crash == null ? 'killed (kill -9, out of memory), a crash, or the '
                  'system going down' : 'crash report $crash'}\n';
  }

  String? _crashReport(DateTime since) {
    try {
      return crashSince?.call(since);
    } catch (_) {
      return null;
    }
  }

  void _rollIfFull(int adding) {
    if (_size == 0 || _size + adding <= maxBytes) return;
    close();
    File(path).renameSync(previousPath);
    _size = 0;
  }
}

/// Writes [message] to [EventLog.current], if there is one.
void appEvent(String category, String message) =>
    EventLog.current?.record(category, message);

/// Writes how the app is ending ([EventLog.exitCategory]): `quit`,
/// `SIGTERM`.
void appExit(String how) => appEvent(EventLog.exitCategory, how);
