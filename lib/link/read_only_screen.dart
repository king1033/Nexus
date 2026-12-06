import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bao_link/bao_link.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'screen_viewing_authorization.dart';

const screenPreviewWidth = 640;
const screenPreviewHeight = 360;
const maxScreenFrameBytes = 4 * 1024 * 1024;

class ReadOnlyScreenFrame {
  const ReadOnlyScreenFrame(this.bytes, this.timestampMs, this.flags);
  final Uint8List bytes;
  final int timestampMs;
  final int flags;
}

abstract interface class ReadOnlyScreenCapture {
  Future<ReadOnlyScreenFrame?> nextFrame();
  Future<void> close();
}

typedef StartReadOnlyScreenCapture = Future<ReadOnlyScreenCapture> Function(
  ScreenViewingDisplay display,
  Future<void> revoked,
);

typedef ListScreenModes = Future<List<Map<String, Object?>>> Function(
  ScreenViewingDisplay display,
);

/// A native controller for exactly one approved display and channel lifetime.
abstract interface class ScreenControlSession {
  ValueListenable<bool> get localInputActive;
  Future<void> get ended;
  Future<void> send(Uint8List packet);
  Future<bool> setResolution(int width, int height);
  Future<void> close();
}

typedef StartScreenControl = Future<ScreenControlSession> Function(
  ScreenViewingDisplay display,
  int displayId,
  Future<void> revoked,
);

/// The BaoCode screen handshake for one desktop-approved capture target.
class ReadOnlyScreen {
  ReadOnlyScreen(
    this.displays,
    this.authorization,
    this.startCapture, {
    this.listModes,
    this.startControl,
  });

  final ValueListenable<List<ScreenViewingDisplay>> displays;
  final ScreenViewingAuthorization authorization;
  final StartReadOnlyScreenCapture startCapture;
  final ListScreenModes? listModes;
  final StartScreenControl? startControl;
  final _ids = Map<ScreenViewingDisplay, int>.identity();
  int _nextId = 1;
  bool _enabled = false;
  int _enableGeneration = 0;
  bool _busy = false;
  final _cleanup = <Future<void>>{};
  int? _viewingTarget;
  Future<bool> Function(int width, int height)? _changeResolution;
  Future<Map<String, Object?>> Function(String? writeText)? _useClipboard;

  bool _controlEnabled = false;

  bool get enabled => _enabled;
  bool get supportsControl => startControl != null;
  bool get controlEnabled => enabled && _controlEnabled;
  bool get viewing =>
      authorization.current?.phase == ScreenViewingPhase.viewing;
  bool get controlling => viewing && authorization.current!.control;

  void setEnabled(bool value) {
    _enabled = value;
    _enableGeneration++;
    if (!value) {
      _controlEnabled = false;
      if (authorization.current case final request?) {
        authorization.invalidate(request);
      }
    }
  }

  void setControlEnabled(bool value) {
    _controlEnabled = value && enabled && supportsControl;
    if (authorization.current case final request?
        when request.control && !_controlEnabled) {
      authorization.invalidate(request);
    }
  }

  Future<void> stop() async {
    setEnabled(false);
    await Future.wait(_cleanup);
  }

  void _refreshIds() {
    final live = Set<ScreenViewingDisplay>.identity()..addAll(displays.value);
    _ids.removeWhere((target, _) => !live.contains(target));
    for (final target in live) {
      if (!_ids.containsKey(target) && _nextId <= 0xffff) {
        _ids[target] = _nextId++;
      }
    }
  }

  List<Map<String, Object?>> get _targets => [
    for (final entry in _ids.entries)
      {
        'id': entry.value,
        'name': entry.key.label,
        'width': screenPreviewWidth,
        'height': screenPreviewHeight,
      },
  ];

  Map<String, Object?> _permissions(bool input) => {
    'platform': 'windows',
    'screen': true,
    'input': input,
  };

  bool get _canControlDisplay =>
      controlEnabled && displays.value.any((display) => !display.viewOnly);

  LinkScreenCapability get capability => LinkScreenCapability(
    enabled: enabled,
    canControl: _canControlDisplay,
    permissionScreen: true,
    permissionInput: _canControlDisplay,
    viewing: viewing,
  );

  Map<String, Object?> status() {
    _refreshIds();
    return {
      ...capability.toJson(),
      'allowView': enabled,
      'allowControl': _canControlDisplay,
      'controlling': controlling,
      'platform': 'windows',
      'permissions': _permissions(_canControlDisplay),
      'displays': enabled ? _targets : const [],
      if (enabled && _ids.isNotEmpty)
        'activeDisplay': (viewing ? _viewingTarget : null) ?? _ids.values.first,
    };
  }

  Future<Map<String, Object?>> resolutionModes(
    Object? wanted,
    bool Function() isPaired,
  ) async {
    if (!enabled) {
      throw const LinkRemoteException('disabled', 'Screen viewing is disabled');
    }
    final list = listModes;
    if (list == null) {
      throw const LinkRemoteException(LinkErrors.unknown, 'Unknown request');
    }
    final display = _target(wanted ?? (viewing ? _viewingTarget : null));
    final generation = _enableGeneration;
    final modes = await list(display.key);
    if (!isPaired() ||
        generation != _enableGeneration ||
        !displays.value.any((target) => identical(target, display.key))) {
      throw const LinkRemoteException('notFound', 'Display is unavailable');
    }
    return {'displayId': display.value, 'modes': modes};
  }

  Future<Map<String, Object?>> setResolution(
    Map<String, Object?> params,
    ScreenViewingRequest? owner,
  ) async {
    final change = _changeResolution;
    if (!controlling ||
        !identical(owner, authorization.current) ||
        change == null) {
      throw const LinkRemoteException(
        'disabled',
        'An active control grant is required',
      );
    }
    final target = _viewingTarget!;
    final wanted = params['displayId'];
    if (wanted != null && (wanted is! int || wanted != target)) {
      throw const LinkRemoteException('notFound', 'Display is not authorized');
    }
    final width = params['width'];
    final height = params['height'];
    if (width is! int ||
        height is! int ||
        width < 640 ||
        height < 480 ||
        width > 65535 ||
        height > 65535 ||
        !await change(width, height)) {
      return {'ok': false};
    }
    return {'ok': true, 'displayId': target, 'width': width, 'height': height};
  }

  static const _maxClipboardBytes = 64 * 1024;

  static bool _validClipboardText(String text) =>
      text.length <= _maxClipboardBytes &&
      !text.contains('\u0000') &&
      utf8.encode(text).length <= _maxClipboardBytes;

  Future<Map<String, Object?>> clipboard(
    ScreenViewingRequest? owner, {
    required bool write,
    Object? text,
  }) async {
    final use = _useClipboard;
    if (!controlling ||
        !identical(owner, authorization.current) ||
        use == null) {
      throw const LinkRemoteException(
        'disabled',
        'An active control grant is required',
      );
    }
    if (write && (text is! String || !_validClipboardText(text))) {
      throw const LinkRemoteException('invalid', 'Invalid clipboard text');
    }
    return use(write ? text as String : null);
  }

  MapEntry<ScreenViewingDisplay, int> _target(Object? wanted) {
    _refreshIds();
    final target = wanted == null
        ? _ids.entries.firstOrNull
        : _ids.entries.where((entry) => entry.value == wanted).firstOrNull;
    if (target == null || (wanted != null && wanted is! int)) {
      throw const LinkRemoteException('notFound', 'Display is unavailable');
    }
    return target;
  }

  Future<Map<String, Object?>> open(
    Map<String, Object?> params,
    LinkChannel channel,
    ScreenViewingRequest? Function(ScreenViewingDisplay, bool control) request,
  ) async {
    if (!enabled) {
      throw const LinkRemoteException('disabled', 'Screen viewing is disabled');
    }
    if (_busy) {
      throw const LinkRemoteException(
        'busy',
        'A screen request is already open',
      );
    }
    final mode = params['mode'];
    final control = mode == 'control';
    if (control ? !controlEnabled : mode != null && mode != 'preview') {
      throw const LinkRemoteException('disabled', 'Screen mode is unavailable');
    }
    if (displays.value.isEmpty) {
      throw const LinkRemoteException('noDisplay', 'No displays available');
    }
    final target = _target(params['displayId'] ?? params['display']);
    if (control && target.key.viewOnly) {
      throw const LinkRemoteException('disabled', 'The display is view-only');
    }
    final ticket = request(target.key, control);
    if (ticket == null || ticket.control != control) {
      throw const LinkRemoteException(
        'unavailable',
        'Screen request unavailable',
      );
    }
    _busy = true;
    bool allowed() =>
        enabled &&
        (!control || controlEnabled) &&
        !channel.isClosed &&
        authorization.isAllowed(ticket);
    void revoke() => authorization.invalidate(ticket);
    unawaited(channel.done.then((_) => revoke()));
    var sent = 0;
    var acknowledged = 0;
    var inputAck = 1;
    ({int width, int height, Completer<bool> reply})? pendingMode;
    void completeMode(bool switched) {
      final mode = pendingMode;
      pendingMode = null;
      mode?.reply.complete(switched);
    }

    final clock = Stopwatch()..start();
    var progress = 0;
    ScreenControlSession? controller;
    var yieldGeneration = 0;
    var statusDirty = false;
    void onLocalInput() {
      yieldGeneration++;
      statusDirty = true;
    }

    Future<void>? closingControl;
    Future<void> closeControl() async {
      final input = controller;
      if (input == null) return;
      input.localInputActive.removeListener(onLocalInput);
      await (closingControl ??= input.close());
    }

    unawaited(
      ticket.ended
          .then((_) {
            completeMode(false);
            return closeControl();
          })
          .catchError((Object _) {}),
    );
    var inputTail = Future<void>.value();
    var queued = 0;
    var clipboardBusy = false;
    channel.incoming.listen((bytes) {
      if (!allowed() || bytes.isEmpty) return;
      if (bytes[0] == 0x12 && bytes.length == 9) {
        final sequence = ByteData.sublistView(bytes)
            .getUint32(1, Endian.little);
        if (sequence > acknowledged && sequence <= sent) {
          acknowledged = sequence;
          progress = clock.elapsedMilliseconds;
        }
      }
      final input = controller;
      if (input == null ||
          clipboardBusy ||
          input.localInputActive.value ||
          pendingMode != null ||
          acknowledged < inputAck ||
          bytes[0] != 0x10 ||
          bytes.length < 3 ||
          bytes.length > 4100) {
        return;
      }
      if (queued >= 32) {
        revoke();
        return;
      }
      queued++;
      final generation = yieldGeneration;
      inputTail = inputTail.then((_) async {
        try {
          if (allowed() &&
              !clipboardBusy &&
              pendingMode == null &&
              acknowledged >= inputAck &&
              generation == yieldGeneration &&
              !input.localInputActive.value) {
            await input.send(bytes).timeout(const Duration(seconds: 2));
          }
        } on Object {
          revoke();
        } finally {
          queued--;
        }
      });
    }, onError: (Object _) => revoke());

    final settled = Completer<void>();
    _cleanup.add(settled.future);
    void finishCleanup() {
      _cleanup.remove(settled.future);
      settled.complete();
    }

    Future<ReadOnlyScreenCapture?>? starting;
    ReadOnlyScreenCapture? capture;
    var handedOff = false;
    try {
      if (!await ticket.decision || !allowed()) {
        throw const LinkRemoteException(
          'denied',
          'Desktop declined screen viewing',
        );
      }
      // Retire a result that arrives after exit or timeout, even if a factory
      // cannot cancel its startup immediately.
      var waiting = true;
      try {
        starting = startCapture(target.key, ticket.ended).then((result) async {
          try {
            if (!waiting || !allowed()) return null;
            if (control) {
              final input = await startControl!(
                target.key,
                target.value,
                ticket.ended,
              );
              if (!waiting || !allowed()) {
                await input.close();
                return null;
              }
              controller = input;
              input.localInputActive.addListener(onLocalInput);
              unawaited(input.ended.then((_) => revoke()));
            }
            capture = result;
            return result;
          } finally {
            if (!identical(capture, result)) await result.close();
          }
        });
        await Future.any<ReadOnlyScreenCapture?>([
          starting,
          ticket.ended.then((_) => null),
        ]).timeout(const Duration(seconds: 8));
      } on Object {
        throw const LinkRemoteException(
          'unavailable',
          'Screen capture could not start',
        );
      } finally {
        waiting = false;
      }
      final captures = capture;
      if (captures == null ||
          !allowed() ||
          !authorization.markViewing(ticket)) {
        throw const LinkRemoteException(
          'cancelled',
          'Desktop ended screen viewing',
        );
      }
      _viewingTarget = target.value;
      final description = {
        'canControl': control,
        'mode': control ? 'control' : 'preview',
        'activeDisplay': target.value,
        'displays': _targets,
      };
      final stopChannel = ticket.ended.then((_) => channel.close());
      Future<void> sendStatus() {
        statusDirty = false;
        return channel
            .send(
              Uint8List.fromList([
                0x02,
                ...utf8.encode(
                  jsonEncode({
                    ...description,
                    'locked': false,
                    if (controller case final input?)
                      'localInputActive': input.localInputActive.value,
                  }),
                ),
              ]),
            )
            .timeout(const Duration(seconds: 5));
      }

      if (controller case final input?) {
        bool readyForClipboard() =>
            allowed() && pendingMode == null && acknowledged >= inputAck;
        const clipboardUnavailable = LinkRemoteException(
          'unavailable',
          'Screen control is unavailable',
        );
        _useClipboard = (writeText) async {
          if (clipboardBusy) {
            throw const LinkRemoteException(
              'busy',
              'A clipboard request is already open',
            );
          }
          if (!readyForClipboard() || input.localInputActive.value) {
            throw clipboardUnavailable;
          }
          // Drain an in-flight input and discard queued input before showing
          // a button the remote user must never be able to operate.
          clipboardBusy = true;
          yieldGeneration++;
          try {
            await inputTail;
            if (!readyForClipboard() || input.localInputActive.value) {
              throw clipboardUnavailable;
            }
            final prompt = authorization.requestClipboard(
              ticket,
              write: writeText != null,
              localInputActive: input.localInputActive,
            );
            if (prompt == null) throw clipboardUnavailable;
            final approved = await prompt.decision;
            if (!readyForClipboard()) throw clipboardUnavailable;
            if (!approved) {
              throw const LinkRemoteException(
                'denied',
                'Desktop did not approve clipboard access',
              );
            }
            if (writeText != null) {
              await Clipboard.setData(ClipboardData(text: writeText));
              if (!readyForClipboard()) throw clipboardUnavailable;
              return {'ok': true, 'pasted': false};
            }
            final text =
                (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
            if (!readyForClipboard()) throw clipboardUnavailable;
            if (!_validClipboardText(text)) {
              throw const LinkRemoteException(
                'invalid',
                'Invalid clipboard text',
              );
            }
            return {'text': text};
          } finally {
            clipboardBusy = false;
          }
        };
        _changeResolution = (width, height) async {
          if (!allowed() ||
              clipboardBusy ||
              pendingMode != null ||
              acknowledged < inputAck ||
              input.localInputActive.value) {
            return false;
          }
          final reply = Completer<bool>();
          pendingMode = (width: width, height: height, reply: reply);
          ++yieldGeneration;
          return reply.future;
        };
      }

      Future<void> send() async {
        var video = captures;
        Future<ReadOnlyScreenCapture?>? restarting;
        var creditFloor = 0;
        var needsKeyframe = true;
        try {
          await sendStatus();
          while (allowed()) {
            await Future<void>.delayed(const Duration(milliseconds: 67));
            if (!allowed()) break;
            if (pendingMode case final mode?) {
              // Finish any in-flight input before moving the coordinate space.
              await inputTail;
              if (!allowed()) break;
              final switched =
                  !controller!.localInputActive.value &&
                  await controller!
                      .setResolution(mode.width, mode.height)
                      .timeout(const Duration(seconds: 5));
              if (!allowed()) break;
              if (switched) {
                await video.close();
                if (!allowed()) break;
                var waitingForVideo = true;
                try {
                  restarting = startCapture(target.key, ticket.ended).then((
                    next,
                  ) async {
                    if (!waitingForVideo || !allowed()) {
                      await next.close();
                      return null;
                    }
                    return video = next;
                  });
                  final next = await Future.any<ReadOnlyScreenCapture?>([
                    restarting,
                    ticket.ended.then((_) => null),
                  ]).timeout(const Duration(seconds: 8));
                  if (next == null) break;
                } finally {
                  waitingForVideo = false;
                }
                if (!allowed()) break;
                creditFloor = sent;
                inputAck = sent + 1;
                needsKeyframe = true;
                statusDirty = true;
              }
              completeMode(switched);
            }
            if (statusDirty) await sendStatus();
            if (!allowed()) break;
            final credited = acknowledged < creditFloor
                ? creditFloor
                : acknowledged;
            if (sent > credited &&
                clock.elapsedMilliseconds - progress >= 5000) {
              break;
            }
            if (sent - credited >= 2) continue;
            final frame = await video.nextFrame().timeout(
              const Duration(seconds: 3),
            );
            if (!allowed()) break;
            if (frame == null) continue;
            if (frame.bytes.isEmpty ||
                frame.bytes.length > maxScreenFrameBytes) {
              break;
            }
            if (needsKeyframe && (frame.flags & 3) != 3) continue;
            needsKeyframe = false;
            if (sent == credited) progress = clock.elapsedMilliseconds;
            await channel
                .send(_packet(++sent, target.value, frame, control))
                .timeout(const Duration(seconds: 5));
          }
        } on Object {
          // A failed read or write ends the session. The next request needs consent.
        } finally {
          revoke();
          _changeResolution = null;
          _useClipboard = null;
          _viewingTarget = null;
          completeMode(false);
          try {
            await Future.wait([
              stopChannel,
              video.close(),
              closeControl(),
              if (restarting != null)
                restarting.then<void>((_) {}, onError: (Object _) {}),
            ]);
          } finally {
            _busy = false;
            finishCleanup();
          }
        }
      }

      handedOff = true;
      unawaited(send().catchError((Object _) {}));
      return {
        ...description,
        'ok': true,
        'codec': 'h264',
        'width': screenPreviewWidth,
        'height': screenPreviewHeight,
        'permissions': _permissions(control),
      };
    } finally {
      if (!handedOff) {
        revoke();
        try {
          await Future.wait([
            if (capture != null) capture!.close(),
            closeControl(),
          ]);
        } finally {
          _busy = false;
          // A revoked startup can return after this channel has already ended.
          // Keep it in the exit barrier until the resulting helper is closed.
          if (capture == null && starting != null) {
            unawaited(
              starting.then<void>(
                (_) => finishCleanup(),
                onError: (Object _) => finishCleanup(),
              ),
            );
          } else {
            finishCleanup();
          }
        }
      }
    }
  }

  static Uint8List _packet(
    int sequence,
    int target,
    ReadOnlyScreenFrame frame,
    bool control,
  ) {
    final packet = Uint8List(16 + frame.bytes.length);
    ByteData.sublistView(packet)
      ..setUint8(0, 0x01)
      ..setUint32(1, sequence, Endian.little)
      ..setUint32(5, frame.timestampMs, Endian.little)
      ..setUint8(9, (frame.flags & 3) | (control ? 4 : 0))
      ..setUint16(10, screenPreviewWidth, Endian.little)
      ..setUint16(12, screenPreviewHeight, Endian.little)
      ..setUint16(14, target, Endian.little);
    packet.setRange(16, packet.length, frame.bytes);
    return packet;
  }
}
