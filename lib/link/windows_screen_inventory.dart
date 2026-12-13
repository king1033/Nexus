import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'read_only_screen.dart';
import 'screen_viewing_authorization.dart';

class WindowsScreenDisplay extends ScreenViewingDisplay {
  WindowsScreenDisplay._(
    String name,
    this.source,
    this.target, {
    required super.viewOnly,
    required super.isRdp,
  }) : super(name.isEmpty ? _number(source) : '$name · ${_number(source)}');

  /// GDI source name, comparable with a DXGI output's DeviceName.
  final String source;

  /// Windows monitor interface path. Local identity only, never a wire ID.
  final String target;

  static String _number(String source) =>
      source.startsWith(r'\\.\') ? source.substring(4) : source;
}

/// A snapshot of the current Windows display topology, independent of capture.
class WindowsScreenInventory extends ChangeNotifier
    implements ValueListenable<List<WindowsScreenDisplay>> {
  static const _channel = MethodChannel('nexus/screen-displays');

  List<WindowsScreenDisplay> _value = const [];
  bool _confirmedHeadless = false;
  int _generation = 0;
  Future<void>? _refreshing;
  Stopwatch? _lastEmptyCheck;
  bool _disposed = false;
  int _nextControlId = 0;
  _WindowsScreenControl? _control;

  @override
  List<WindowsScreenDisplay> get value => _value;

  /// The current native snapshot confirmed zero paths on an active console.
  bool get confirmedHeadless => _confirmedHeadless;

  Future<void> start() async {
    _channel.setMethodCallHandler((call) async {
      if (_disposed) return;
      if (call.method == 'controlYield') {
        if (call.arguments case {
          'session': final int id,
          'active': final bool active,
        }) {
          final control = _control;
          if (control != null && control.id == id) {
            control.setLocalInput(active);
          }
        }
        return;
      }
      if (call.method == 'controlEnded') {
        if (_control case final control? when control.id == call.arguments) {
          control.markEnded();
        }
        return;
      }
      if (call.method != 'topologyChanged') return;
      // Invalidate old grants immediately, not after the native query. Even
      // an identical reply is a new topology epoch after this signal.
      final hadDisplays = _value.isNotEmpty;
      _value = const [];
      unawaited(_refresh());
      if (hadDisplays) notifyListeners();
    });
    await _refresh();
  }

  Future<ScreenControlSession> startControl(
    ScreenViewingDisplay display,
    int displayId,
    Future<void> revoked,
  ) async {
    if (display is! WindowsScreenDisplay ||
        _disposed ||
        display.viewOnly ||
        !_value.contains(display) ||
        _control != null) {
      throw StateError('Display control unavailable');
    }
    final control = _WindowsScreenControl(++_nextControlId, _channel, () {
      _control = null;
    });
    _control = control;
    unawaited(revoked.then((_) => control.close()).catchError((Object _) {}));
    try {
      final started = await _channel.invokeMethod<bool>('startControl', {
        'session': control.id,
        'displayId': displayId,
        'source': display.source,
        'target': display.target,
      });
      if (started != true || control.inactive || !_value.contains(display)) {
        throw StateError('Display control unavailable');
      }
      return control;
    } on Object {
      await control.close();
      rethrow;
    }
  }

  /// A virtual output can become active after the topology notification was
  /// handled. Recheck an empty inventory without replacing a live snapshot.
  Future<void> refreshIfEmpty() async {
    if (_disposed || _value.isNotEmpty) return;
    if (_refreshing case final pending?) return pending;
    if ((_lastEmptyCheck?.elapsedMilliseconds ?? 1000) < 1000) return;
    _lastEmptyCheck = Stopwatch()..start();
    await _refresh();
  }

  Future<void> _refresh() async {
    _confirmedHeadless = false;
    final pending = _readPaths(++_generation);
    _refreshing = pending;
    try {
      await pending;
    } finally {
      if (identical(_refreshing, pending)) _refreshing = null;
    }
  }

  Future<void> _readPaths(int generation) async {
    List<WindowsScreenDisplay> next;
    var confirmedHeadless = false;
    try {
      final snapshot = await _channel.invokeMethod<Object?>('activePaths');
      if (snapshot
          case {'state': final String state, 'paths': final List<Object?> raw}
          when const {'console', 'rdp', 'inactive', 'other'}.contains(state)) {
        next = _parse(raw, isRdp: state == 'rdp');
        confirmedHeadless = state == 'console' && raw.isEmpty;
      } else {
        throw const FormatException('Invalid display snapshot');
      }
    } on PlatformException {
      next = const [];
    } on MissingPluginException {
      next = const [];
    } on FormatException {
      next = const [];
    }
    if (_disposed || generation != _generation) return;
    _confirmedHeadless = confirmedHeadless;
    if (_value.isEmpty && next.isEmpty) return;
    _value = next;
    notifyListeners();
  }

  Future<List<Map<String, Object?>>> listModes(
    ScreenViewingDisplay display,
  ) async {
    if (display is! WindowsScreenDisplay || !_value.contains(display)) {
      return const [];
    }
    final Object? raw;
    try {
      raw = await _channel.invokeMethod<Object?>('listModes', {
        'source': display.source,
        'target': display.target,
      });
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
    if (!_value.contains(display) || raw is! List) return const [];
    return [
      for (final row in raw)
        if (row
            case {
              'width': final int width,
              'height': final int height,
              'refreshHz': final int hz,
              'current': final bool current,
            }
            when width > 0 && height > 0 && hz >= 0)
          {
            'width': width,
            'height': height,
            'scale': 1.0,
            'refreshHz': hz,
            'current': current,
          },
    ];
  }

  static List<WindowsScreenDisplay> _parse(Object? raw, {required bool isRdp}) {
    if (raw is! List) throw const FormatException('Expected display paths');
    final paths = <WindowsScreenDisplay>[];
    final sourceCounts = <String, int>{};
    final targetCounts = <String, int>{};
    for (final row in raw) {
      if (row
          case {
            'source': final String source,
            'target': final String target,
            'name': final String name,
          }
          when source.isNotEmpty) {
        paths.add(
          WindowsScreenDisplay._(
            name,
            source,
            target,
            viewOnly: row['viewOnly'] == true,
            isRdp: isRdp,
          ),
        );
        sourceCounts.update(
          source.toUpperCase(),
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        targetCounts.update(
          target.toUpperCase(),
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      } else {
        throw const FormatException('Invalid display path');
      }
    }
    return List.unmodifiable(
      paths.where(
        (path) =>
            path.target.isNotEmpty &&
            sourceCounts[path.source.toUpperCase()] == 1 &&
            targetCounts[path.target.toUpperCase()] == 1,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    _value = const [];
    _confirmedHeadless = false;
    if (_control case final control?) {
      unawaited(control.close().catchError((Object _) {}));
    }
    super.dispose();
  }
}

class _WindowsScreenControl implements ScreenControlSession {
  _WindowsScreenControl(this.id, this._channel, this._onClosed);

  final int id;
  final MethodChannel _channel;
  final VoidCallback _onClosed;
  final _localInput = ValueNotifier(false);
  final _ended = Completer<void>();
  Future<void>? _closing;

  bool get inactive => _closing != null || _ended.isCompleted;

  @override
  ValueListenable<bool> get localInputActive => _localInput;

  @override
  Future<void> get ended => _ended.future;

  void markEnded() {
    if (!_ended.isCompleted) _ended.complete();
  }

  void setLocalInput(bool active) {
    if (!inactive) _localInput.value = active;
  }

  @override
  Future<void> send(Uint8List packet) async {
    if (inactive || _localInput.value) return;
    await _channel.invokeMethod<void>('sendControlInput', {
      'session': id,
      'packet': packet,
    });
  }

  @override
  Future<bool> setResolution(int width, int height) async {
    if (inactive || _localInput.value) return false;
    return await _channel.invokeMethod<bool>('setControlResolution', {
              'session': id,
              'width': width,
              'height': height,
            }) ==
            true &&
        !inactive;
  }

  @override
  Future<void> close() => _closing ??= _stop();

  Future<void> _stop() async {
    markEnded();
    try {
      await _channel.invokeMethod<void>('stopControl', {'session': id});
    } finally {
      _localInput.dispose();
      _onClosed();
    }
  }
}
