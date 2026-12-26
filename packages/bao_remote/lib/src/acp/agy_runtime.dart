import 'dart:convert';

import 'acp_connection.dart';
import 'agy_quota.dart';

/// Google's Antigravity CLI (`agy`) as BaoCode runs it: installed by the
/// app from Google's own release feed, its conversations kept in a folder
/// of the app's (`--gemini-dir`), apart from the user's terminal; signed in
/// as agy is (its sign-in is the system's, shared with the terminal's).
///
/// Only the Agent Client Protocol is spoken to it ([AcpConnection]).
abstract interface class AgyRuntime implements AgySessionRuntime {
  /// The version Google's feed offers for this machine. Throws
  /// [AgyUnavailable] when it could not be asked.
  Future<String> latestVersion();

  /// Downloads Google's build for this machine and installs it, telling
  /// [onProgress] how far it got (0 to 1). The one before stays until the
  /// new one starts; sessions under way keep theirs.
  Future<void> install({void Function(double progress)? onProgress});

  /// The models the account has, as `agy models` lists them. Throws
  /// [AgyUnavailable] (with [AgyUnavailable.signIn] when not signed in).
  Future<List<AgyModel>> models({bool refresh = false});

  /// The signed-in account from the last successful local model probe, if known.
  String? get signedInAccount;

  Future<AgyQuota> quota({bool refresh = false});
  AgyQuota? get cachedQuota;
  Stream<void> get quotaChanges;

  /// Signs in with a Google account in the browser (ACP `authenticate`);
  /// completes once signed in. Given up once [cancel] completes.
  Future<void> signIn({Future<void>? cancel});

  /// Signs out (ACP `logout`): the terminal's agy too, whose sign-in it is.
  Future<void> signOut();

  /// Deletes what agy keeps of conversation [sessionId], for good. Its
  /// process is to be ended first.
  Future<void> deleteSession(String sessionId);

  /// Ends every agy this app started (as it quits).
  Future<void> stopAll();
}

/// The execution part of the runtime. Account management stays separate.
abstract interface class AgySessionRuntime {
  Future<String?> version();
  Future<AcpTransport> start(String cwd);
  void warm();
}

/// A model of the account's, as the picker offers it: thinking levels
/// listed apart (`gemini-3.8-flash` with low, medium and high), as ACP
/// picks them (`thought_level`).
class AgyModel {
  const AgyModel(this.id, this.label, {this.efforts = const []});

  final String id;
  final String label;

  /// Its thinking levels, least first; none when it has no choice of them.
  final List<String> efforts;

  @override
  bool operator ==(Object other) =>
      other is AgyModel &&
      other.id == id &&
      other.label == label &&
      other.efforts.length == efforts.length &&
      efforts.indexed.every((item) => other.efforts[item.$1] == item.$2);

  @override
  int get hashCode => Object.hash(id, label, Object.hashAll(efforts));

  @override
  String toString() => 'AgyModel($id, $label, $efforts)';
}

/// What this app tells agy of itself as it connects (`initialize`): no
/// files or terminals of its own to offer (agy reads and runs them itself);
/// forms to put to the user (`elicitation/create`, its questions: without
/// them, agy's ask_question is never put to the user, the turn ended).
const agyHello = {
  'protocolVersion': 1,
  'clientCapabilities': {
    'fs': {'readTextFile': false, 'writeTextFile': false},
    'terminal': false,
    'elicitation': {'form': <String, Object?>{}},
  },
  'clientInfo': {'name': 'baocode', 'title': 'BaoCode', 'version': '1'},
};

/// The thinking levels agy names its models with (`-high`), least first.
const agyEfforts = ['low', 'medium', 'high'];

/// `agy models`' lines (`<id>\t<label>`) as models: those that differ only
/// by a thinking level (`gemini-3.8-flash-high`, `…-low`) as one, its
/// levels its efforts, its label without the level.
List<AgyModel> parseAgyModels(String output) {
  final rows = <(String, String)>[];
  for (final line in output.split('\n')) {
    final parts = line.split('\t');
    if (parts.length < 2) continue;
    final id = parts[0].trim();
    if (id.isEmpty || id.contains(' ')) continue;
    rows.add((id, parts.sublist(1).join('\t').trim()));
  }
  final levels = RegExp('-(${agyEfforts.join('|')})\$');
  final byBase = <String, List<(String, String, String)>>{};
  for (final (id, label) in rows) {
    final match = levels.firstMatch(id);
    if (match == null) continue;
    byBase.putIfAbsent(id.substring(0, match.start), () => []).add((
      id,
      label,
      match.group(1)!,
    ));
  }
  final models = <AgyModel>[];
  final done = <String>{};
  for (final (id, label) in rows) {
    final match = levels.firstMatch(id);
    final base = match == null ? null : id.substring(0, match.start);
    if (base != null && (byBase[base]?.length ?? 0) > 1) {
      if (!done.add(base)) continue;
      final variants = byBase[base]!;
      models.add(
        AgyModel(
          base,
          label.replaceFirst(RegExp(r'\s*\((Low|Medium|High)\)$'), ''),
          efforts: [
            for (final level in agyEfforts)
              if (variants.any((v) => v.$3 == level)) level,
          ],
        ),
      );
      continue;
    }
    if (done.add(id)) models.add(AgyModel(id, label));
  }
  return models;
}

/// agy could not be run: not installed, not signed in, or failing.
/// Outcome of synchronizing the local Antigravity credential identity.
class AgyCredentialSyncResult {
  const AgyCredentialSyncResult({
    required this.changed,
    this.switched = false,
    this.account,
    this.fingerprint,
  });

  static const unchanged = AgyCredentialSyncResult(changed: false);

  /// Whether cached account models or quota were dropped because the active
  /// account changed.
  final bool changed;

  /// Whether this was an account switch from a previously observed account
  /// rather than the first observation.
  final bool switched;

  /// The active account's email, if available in the credential.
  final String? account;

  /// Stable opaque fingerprint of the current credential (e.g. SHA-256 of
  /// account + refresh token, or keychain modification stamp).
  final String? fingerprint;
}

/// Optional capability on an [AgyRuntime] to detect local credential switches
/// without prompting the user.
abstract interface class AgyCredentialSync {
  Future<AgyCredentialSyncResult> syncCredentials();
}

/// Masks an email address for UI notices (e.g. `alice.smith@gmail.com` ->
/// `al***th@gmail.com`, `bob@gmail.com` -> `b***@gmail.com`).
String maskEmail(String email) {
  final trimmed = email.trim();
  final at = trimmed.indexOf('@');
  if (at <= 0 || at >= trimmed.length - 1) return trimmed;
  final local = trimmed.substring(0, at);
  final domain = trimmed.substring(at);
  final masked = switch (local.length) {
    <= 3 => '${local[0]}***',
    4 => '${local[0]}***${local[3]}',
    _ => '${local.substring(0, 2)}***${local.substring(local.length - 2)}',
  };
  return '$masked$domain';
}

/// Extracts the `email` claim from a JWT `id_token` payload (used by third-party
/// account switchers such as Cockpit Tools that store `id_token` instead of
/// `id_token_email`). Does not verify signatures or retain the token.
String? extractJwtEmail(Object? token) {
  if (token is! String) return null;
  final parts = token.trim().split('.');
  if (parts.length < 2 || parts[1].isEmpty) return null;
  try {
    final normalized = base64Url.normalize(parts[1]);
    final decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
    if (decoded is Map && decoded['email'] is String) {
      final email = (decoded['email'] as String).trim();
      return email.isEmpty ? null : email;
    }
  } on Object {
    // Ignore malformed JWT payloads.
  }
  return null;
}

class AgyUnavailable implements Exception {
  const AgyUnavailable(
    this.message, {
    this.notInstalled = false,
    this.signIn = false,
    this.detail,
  });

  final String message;
  final bool notInstalled;

  /// Whether signing in is what it takes.
  final bool signIn;
  final String? detail;

  @override
  String toString() => detail == null ? message : '$message\n$detail';
}

final _signInRequired = RegExp(
  r'\b(?:auth(?:entication)? required|not authenticated|(?:please |must )?(?:sign[ -]?in|log[ -]?in)(?: to| required)|not (?:signed|logged) in|sign(?:ed)? out|reauthentication required)\b',
  caseSensitive: false,
);

bool isAgySignInRequired(String text) => _signInRequired.hasMatch(text);
