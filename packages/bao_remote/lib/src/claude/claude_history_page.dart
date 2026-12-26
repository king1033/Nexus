import '../acp/swarm_model.dart';

/// Some of a kept session's conversation, along the branch it ended on:
/// its last turns, or those before others already read.
class ClaudeHistoryPage {
  const ClaudeHistoryPage(
    this.entries, {
    this.earlier,
    this.swarm,
    this.subagents = const {},
    this.toolResultTokens,
  });

  /// The whole of it: nothing before.
  const ClaudeHistoryPage.whole(this.entries, {this.toolResultTokens})
    : earlier = null,
      swarm = null,
      subagents = const {};

  factory ClaudeHistoryPage.fromJson(Map<String, Object?> json) =>
      ClaudeHistoryPage(
        [
          for (final entry in json['entries'] as List)
            (entry as Map).cast<String, Object?>(),
        ],
        earlier: json['earlier'] as String?,
        toolResultTokens: switch (json['toolResultTokens']) {
          final Map<Object?, Object?> raw => {
            for (final MapEntry(:key, :value) in raw.entries)
              if (key is String && value is num) key: value.toInt(),
          },
          _ => null,
        },
        subagents: {
          if (json['subagents'] case final Map transcripts)
            for (final MapEntry(key: id, value: steps) in transcripts.entries)
              if (id is String && steps is List)
                id: [
                  for (final step in steps)
                    if (step is Map)
                      SwarmWorkerStep.fromJson(step.cast<String, Object?>()),
                ],
        },
        swarm: switch (json['swarm']) {
          final Map data => SwarmSnapshot.fromJson(
            data.cast<String, Object?>(),
          ),
          _ => null,
        },
      );

  /// Its lines, oldest first.
  final List<Map<String, Object?>> entries;

  /// What to read the turns before it by (`before`); null when it begins
  /// the conversation.
  final String? earlier;

  /// Display-only history, read from the same host as the conversation.
  final SwarmSnapshot? swarm;

  /// Supplemental display steps keyed by the parent Agent tool use ID.
  final Map<String, List<SwarmWorkerStep>> subagents;

  /// Estimated tokens of tool results in the active branch after the last
  /// compaction, summed by tool name (computed from the session index on page
  /// 1 so the caller does not need to re-read the entire `.jsonl`).
  final Map<String, int>? toolResultTokens;

  Map<String, Object?> toJson() => {
    'entries': entries,
    'earlier': earlier,
    if (toolResultTokens != null) 'toolResultTokens': toolResultTokens,
    if (swarm case final snapshot?) 'swarm': snapshot.toJson(),
    if (subagents.isNotEmpty)
      'subagents': {
        for (final MapEntry(key: id, value: steps) in subagents.entries)
          id: [for (final step in steps) step.toJson()],
      },
  };
}

/// A match found inside an unloaded earlier turn of a session's index.
class IndexedTurnHit {
  const IndexedTurnHit({required this.promptUuid, required this.occurrences});

  /// The `uuid` of the user prompt starting the matching turn (or the
  /// matching row's `uuid` if it precedes the first prompt).
  final String promptUuid;

  /// How many matches the search pattern had in that turn's searchable text.
  final int occurrences;
}
