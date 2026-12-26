import 'package:bao_remote/acp.dart' as shared;

import 'agy_runtime_stub.dart'
    if (dart.library.io) 'agy_runtime_io.dart'
    as platform;

export 'package:bao_remote/acp.dart'
    show
        AgyCredentialSync,
        AgyCredentialSyncResult,
        AgyModel,
        AgyQuota,
        AgyUnavailable,
        agyHello,
        agyEfforts,
        extractJwtEmail,
        maskEmail,
        parseAgyModels;

abstract interface class AgyRuntime implements shared.AgyRuntime {
  static AgyRuntime get local => _local ??= platform.localAgyRuntime();
  static AgyRuntime? _local;

  static set local(AgyRuntime runtime) => _local = runtime;
}

/// Broadcast stream emitting updated local Antigravity quotas (or `null`
/// after sign-out), so open quota bars and settings stay in sync.
Stream<shared.AgyQuota?> get agyLocalQuotaUpdates =>
    platform.localAgyQuotaUpdates;
