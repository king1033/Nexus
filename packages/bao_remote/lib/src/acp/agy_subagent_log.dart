import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:meta/meta.dart' show visibleForTesting;

import 'agy_brain_files.dart';
import 'swarm_model.dart';
import 'swarm_watcher.dart' show readWorkerTranscriptTailWithUsageSync;

typedef _Stamp = ({int size, DateTime modified});

/// A live ordinary child already bound to a parent ACP tool. Disk frames
/// supplement the card only; an apparent end on disk does not settle ACP.
class AgySubagentLog {
  AgySubagentLog(
    this._brain,
    this._child,
    this.onSteps,
    this.onStop, {
    this.onUsage,
  });

  final String _brain;
  final String _child;
  final void Function(List<SwarmWorkerStep> steps, int totalTokens) onSteps;
  final void Function() onStop;
  final void Function(List<WorkerUsageEntry> entries)? onUsage;
  @visibleForTesting
  static Duration interval = const Duration(seconds: 1);
  @visibleForTesting
  static Duration idleLimit = const Duration(minutes: 1);
  final _idle = Stopwatch();
  _Stamp? _stamp;
  Timer? _timer;
  bool _reading = false;
  bool _closed = false;
  final Set<int> _reportedUsageSteps = {};

  void start() {
    _timer = Timer.periodic(interval, (_) => unawaited(_poll()));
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
    if (_idle.elapsed >= idleLimit) {
      dispose();
      onStop();
      return;
    }
    _reading = true;
    try {
      final frame = await _read(_brain, _child, _stamp);
      if (_closed || frame == null) return;
      final (stamp, summary, usage) = frame;
      // A half-written or empty file must not clear already displayed steps.
      _stamp = stamp;
      if (!summary.hasTranscript) return;
      _idle.reset();
      final fresh = <WorkerUsageEntry>[
        for (final entry in usage)
          if (_reportedUsageSteps.add(entry.stepIndex)) entry,
      ];
      if (fresh.isNotEmpty) onUsage?.call(fresh);
      onSteps(summary.steps, summary.totalTokens);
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

  static Future<(_Stamp, MemberTranscriptSummary, List<WorkerUsageEntry>)?>
  _read(String brain, String child, _Stamp? previous) => Isolate.run(() {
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
    if (stamp == previous) return null;
    final tail = readWorkerTranscriptTailWithUsageSync(
      file,
      includeToolKeys: true,
    );
    return (stamp, tail.summary, tail.usage);
  });
}
