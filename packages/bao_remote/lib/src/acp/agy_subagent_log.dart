import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'agy_brain_files.dart';
import 'swarm_model.dart';
import 'swarm_watcher.dart' show readWorkerTranscriptTailSync;

typedef _Stamp = ({int size, DateTime modified});

/// A live ordinary child already bound to a parent ACP tool. Disk frames
/// supplement the card only; an apparent end on disk does not settle ACP.
class AgySubagentLog {
  AgySubagentLog(this._brain, this._child, this.onSteps, this.onStop);

  final String _brain;
  final String _child;
  final void Function(List<SwarmWorkerStep>) onSteps;
  final void Function() onStop;
  static const _interval = Duration(seconds: 1);
  static const _idleLimit = Duration(minutes: 1);
  final _idle = Stopwatch();
  _Stamp? _stamp;
  Timer? _timer;
  bool _reading = false;
  bool _closed = false;

  void start() {
    _timer = Timer.periodic(_interval, (_) => unawaited(_poll()));
    unawaited(_poll());
  }

  // Some CLI versions return only a launch acknowledgement from the tool.
  // Keep a short idle window to follow that child's continuing transcript.
  void parentCompleted() {
    _idle.start();
    unawaited(_poll());
  }

  Future<void> _poll() async {
    if (_closed || _reading) return;
    if (_idle.elapsed >= _idleLimit) {
      dispose();
      onStop();
      return;
    }
    _reading = true;
    try {
      final frame = await _read(_brain, _child, _stamp);
      if (_closed || frame == null) return;
      final (stamp, summary) = frame;
      // A half-written or empty file must not clear already displayed steps.
      _stamp = stamp;
      if (!summary.hasTranscript) return;
      _idle.reset();
      onSteps(summary.steps);
      if (!summary.isWorking) {
        dispose();
        onStop();
      }
    } on Exception {
      // Optional local progress never affects the ACP turn.
    } finally {
      _reading = false;
    }
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
    _idle.stop();
  }

  static Future<(_Stamp, MemberTranscriptSummary)?> _read(
    String brain,
    String child,
    _Stamp? previous,
  ) => Isolate.run(() {
    final file = resolveCanonicalAgyBrainFile(brain, [
      child,
      '.system_generated',
      'logs',
      'transcript.jsonl',
    ]);
    if (file == null) return null;
    final stat = file.statSync();
    if (stat.type != FileSystemEntityType.file) return null;
    final stamp = (size: stat.size, modified: stat.modified);
    return stamp == previous
        ? null
        : (stamp, readWorkerTranscriptTailSync(file, includeToolKeys: true));
  });
}
