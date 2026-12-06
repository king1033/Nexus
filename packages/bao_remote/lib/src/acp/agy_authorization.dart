/// The authorization request printed by the Antigravity CLI.
class AgyAuthorization {
  const AgyAuthorization._(this.url, this.redirect, this.state);

  final Uri url;
  final Uri redirect;
  final String state;

  bool get manual => redirect.scheme == 'https';

  static final _url = RegExp(r'''https://[^\s<>"'`]+''');
  static final _punctuation = RegExp(r'[.,;:!?)\]}]+$');
  static final _ansi = RegExp(r'\x1b\[[0-9;?]*[ -/]*[@-~]');
  static final _path = RegExp(r'^/[A-Za-z0-9/_-]{0,160}$');
  static final _code = RegExp(r'^[A-Za-z0-9._~+/=\-]{1,2048}$');

  static bool validCode(String code) =>
      _code.hasMatch(code) && !code.contains(RegExp(r'\s'));

  static AgyAuthorization? fromLine(String line) {
    for (final match in _url.allMatches(line.replaceAll(_ansi, ''))) {
      final candidate = parse(match.group(0)!.replaceFirst(_punctuation, ''));
      if (candidate != null) return candidate;
    }
    return null;
  }

  static AgyAuthorization? parse(String raw) {
    if (raw.length > 8192) return null;
    try {
      final url = Uri.parse(raw);
      if (url.scheme != 'https' ||
          url.authority != 'accounts.google.com' ||
          !const {'/o/oauth2/auth', '/o/oauth2/v2/auth'}.contains(url.path) ||
          url.hasFragment) {
        return null;
      }
      final params = url.queryParametersAll;
      String? one(String key) {
        final values = params[key];
        return values?.length == 1 && values!.single.isNotEmpty
            ? values.single
            : null;
      }

      final state = one('state');
      final redirect = Uri.tryParse(one('redirect_uri') ?? '');
      if (one('client_id') == null ||
          state == null ||
          state.length > 512 ||
          redirect == null ||
          redirect.userInfo.isNotEmpty ||
          redirect.hasFragment ||
          redirect.hasQuery) {
        return null;
      }
      if (redirect.scheme == 'https' &&
          redirect.authority == 'antigravity.google' &&
          redirect.path == '/oauth-callback') {
        return AgyAuthorization._(url, redirect, state);
      }
      if (redirect.scheme != 'http' ||
          !const {'127.0.0.1', '::1', 'localhost'}.contains(redirect.host) ||
          !redirect.hasPort ||
          redirect.port < 1024 ||
          redirect.port > 65535 ||
          !_path.hasMatch(redirect.path)) {
        return null;
      }
      return AgyAuthorization._(url, redirect, state);
    } on FormatException {
      return null;
    }
  }
}
