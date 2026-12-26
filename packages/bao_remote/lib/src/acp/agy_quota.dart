import 'dart:convert';
import 'dart:io';

class AgyQuota {
  const AgyQuota(this.groups, {this.fetchedAt, this.description});

  final List<AgyQuotaGroup> groups;
  final DateTime? fetchedAt;
  final String? description;

  factory AgyQuota.fromJson(Map<String, Object?> json) => AgyQuota(
    [
      if (json['groups'] case final List groups)
        for (final item in groups)
          if (item case final Map entry) ?AgyQuotaGroup._parse(entry),
    ],
    fetchedAt: switch (json['fetched_at']) {
      final String s => DateTime.tryParse(s),
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
      _ => DateTime.now(),
    },
    description: _optionalText(json['description']),
  );

  Map<String, Object?> toJson() => {
    if (fetchedAt != null) 'fetched_at': fetchedAt!.toUtc().toIso8601String(),
    if (description != null) 'description': description,
    'groups': [for (final group in groups) group.toJson()],
  };
}

String? _optionalText(Object? value) => switch (value) {
  final String s when s.trim().isNotEmpty => s.trim(),
  _ => null,
};

class AgyQuotaGroup {
  const AgyQuotaGroup(this.name, this.buckets, {this.description});

  final String name;
  final List<AgyQuotaBucket> buckets;
  final String? description;

  static AgyQuotaGroup? _parse(Map item) {
    if (item case {'name': final String name, 'buckets': final List raw}
        when name.trim().isNotEmpty) {
      final buckets = [
        for (final entry in raw)
          if (entry case final Map bucketJson)
            ?AgyQuotaBucket._parse(bucketJson),
      ];
      if (buckets.isNotEmpty) {
        return AgyQuotaGroup(
          name,
          buckets,
          description: _optionalText(item['description']),
        );
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'name': name,
    if (description != null) 'description': description,
    'buckets': [for (final bucket in buckets) bucket.toJson()],
  };
}

class AgyQuotaBucket {
  const AgyQuotaBucket({
    required this.id,
    required this.window,
    this.name = '',
    required this.remainingFraction,
    this.resetTime,
  });

  final String id;
  final String window;
  final String name;
  final double remainingFraction;
  final DateTime? resetTime;

  /// Consumed fraction in `[0.0, 1.0]`.
  double get usedFraction => (1.0 - remainingFraction).clamp(0.0, 1.0);

  static AgyQuotaBucket? _parse(Map item) {
    if (item
        case {
          'id': final String id,
          'window': final String window,
          'remaining_fraction': final num fraction,
        }
        when id.isNotEmpty &&
            window.isNotEmpty &&
            fraction >= 0 &&
            fraction <= 1) {
      final reset = item['reset_time'];
      final time = reset is String ? DateTime.tryParse(reset) : null;
      return AgyQuotaBucket(
        id: id,
        window: window,
        name: (item['name'] as String? ?? '').trim(),
        remainingFraction: fraction.toDouble(),
        resetTime: time != null && time.millisecondsSinceEpoch > 0
            ? time
            : null,
      );
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'window': window,
    'name': name,
    'remaining_fraction': remainingFraction,
    'reset_time': ?resetTime?.toUtc().toIso8601String(),
  };
}

/// Accepts the structured slash-command result observed in BaoCode's CLI tests.
AgyQuota? parseAgyUsageOutput(String stdout) {
  final trimmed = stdout.trim();
  final envelope =
      _decodeObject(trimmed) ??
      trimmed
          .split('\n')
          .reversed
          .map((line) => _decodeObject(line.trim()))
          .whereType<Map<String, Object?>>()
          .firstOrNull;
  if (envelope == null ||
      (envelope['status'] != null && envelope['status'] != 'SUCCESS') ||
      (envelope['num_turns'] != null && envelope['num_turns'] != 0)) {
    return null;
  }
  if (envelope case {
    'command': {'name': 'usage' || 'quota', 'data': final Map data},
  }) {
    final quota = AgyQuota.fromJson(data.cast<String, Object?>());
    if (quota.groups.isNotEmpty) return quota;
  }
  return null;
}

Map<String, Object?>? _decodeObject(String text) {
  if (!text.startsWith('{')) return null;
  try {
    final value = jsonDecode(text);
    return value is Map<String, Object?> ? value : null;
  } on FormatException {
    return null;
  }
}

final _networkAuthError = RegExp(
  r'token (?:refresh|validation) failed due to network error',
  caseSensitive: false,
);

/// Whether an `agy --log-file` log recorded a transient network failure while
/// refreshing or validating the cached OAuth token (so a generic sign-in prompt
/// on stderr or stdout does not clear the signed-in state).
bool hasAgyNetworkAuthError(String log) => _networkAuthError.hasMatch(log);

/// Reads a bounded tail of the `agy --log-file` at [path] and reports whether
/// it recorded a transient network failure while refreshing or validating the
/// cached OAuth token.
bool agyLogHasNetworkAuthError(String path) {
  try {
    final file = File(path);
    if (!file.existsSync()) return false;
    final input = file.openSync();
    try {
      const limit = 256 * 1024;
      final size = input.lengthSync();
      input.setPositionSync(size > limit ? size - limit : 0);
      return hasAgyNetworkAuthError(
        utf8.decode(input.readSync(limit), allowMalformed: true),
      );
    } finally {
      input.closeSync();
    }
  } on FileSystemException {
    return false;
  }
}
