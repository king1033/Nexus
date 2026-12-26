import 'package:bao_remote/acp.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

import '../claude_code/claude_code_transport.dart';
import 'agy_runtime.dart' as desktop;
import 'agy_runtime_io.dart' show LocalAgyRuntime;

class AgyTransport implements ClaudeCodeTransport {
  AgyTransport._(this._core);

  final AgyTransportCore _core;
  static const syncType = AgyTransportCore.syncType;
  static const idleFor = AgyTransportCore.idleFor;

  // ignore_for_file: invalid_use_of_visible_for_testing_member
  @visibleForTesting
  static Duration get stallAfter => AgyTransportCore.stallAfter;
  @visibleForTesting
  static set stallAfter(Duration value) => AgyTransportCore.stallAfter = value;
  @visibleForTesting
  static Duration get backgroundStallAfter =>
      AgyTransportCore.backgroundStallAfter;
  @visibleForTesting
  static set backgroundStallAfter(Duration value) =>
      AgyTransportCore.backgroundStallAfter = value;
  @visibleForTesting
  static Duration get subagentPollInterval => AgySubagentLog.interval;
  @visibleForTesting
  static set subagentPollInterval(Duration value) =>
      AgySubagentLog.interval = value;
  @visibleForTesting
  static Duration get checkEvery => AgyTransportCore.checkEvery;
  @visibleForTesting
  static set checkEvery(Duration value) => AgyTransportCore.checkEvery = value;
  @visibleForTesting
  static Duration get cancelGrace => AgyTransportCore.cancelGrace;
  @visibleForTesting
  static set cancelGrace(Duration value) =>
      AgyTransportCore.cancelGrace = value;

  static String? get localBrainDir => _brainDir(desktop.AgyRuntime.local);

  static String? _brainDir(desktop.AgyRuntime runtime) =>
      runtime is LocalAgyRuntime
      ? p.join(runtime.home, 'antigravity-cli', 'brain')
      : null;

  static Future<void> forget(
    String sessionId,
    String configDir, {
    desktop.AgyRuntime? runtime,
  }) => AgyTransportCore.forget(
    sessionId,
    configDir,
    deleteSession: (runtime ?? desktop.AgyRuntime.local).deleteSession,
  );

  static Future<ClaudeCodeTransport> start(
    ClaudeLaunch launch, {
    desktop.AgyRuntime? runtime,
    String? brainDir,
  }) async {
    final resolved = runtime ?? desktop.AgyRuntime.local;
    return AgyTransport._(
      await AgyTransportCore.start(
        AgyLaunch(
          cwd: launch.cwd,
          resume: launch.resume,
          model: launch.model,
          permissionMode: launch.permissionMode,
          effort: launch.effort,
          autocompact: launch.autocompact,
          persist: launch.persist,
          directories: launch.directories,
          folderInstructions: launch.folderInstructions,
          instructions: launch.instructions,
          sdkServers: launch.sdkServers,
          flagSettings: launch.settings,
          appendedSystemPrompt: ClaudeLaunch.appendedSystemPrompt,
        ),
        runtime: resolved,
        brainDir: brainDir ?? _brainDir(resolved),
      ),
    );
  }

  @override
  Stream<Map<String, Object?>> get messages => _core.messages;

  @override
  Future<void> get exited => _core.exited;

  @override
  void write(Map<String, Object?> message) => _core.write(message);

  @override
  void close() => _core.close();
}
