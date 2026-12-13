import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bao_link/bao_link.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../platform/event_log.dart';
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

typedef ScreenCaptureProfile = ({
  int maxWidth,
  int maxHeight,
  int fps,
  int bitrateKbps,
});

typedef ScreenFrameSize = ({int width, int height});

ScreenCaptureProfile _captureProfile(
  Map<String, Object?> params,
  ScreenCaptureProfile base,
) {
  int bound(Object? value, int fallback, int min, int max) =>
      value is num && value.isFinite && value > 0
      ? value.clamp(min, max).toInt()
      : fallback;
  return (
    maxWidth: bound(
      params['maxWidth'] ?? params['maxW'],
      base.maxWidth,
      320,
      3840,
    ),
    maxHeight: bound(
      params['maxHeight'] ?? params['maxH'],
      base.maxHeight,
      240,
      2160,
    ),
    fps: bound(params['fps'], base.fps, 1, 60),
    bitrateKbps: bound(params['bitrateKbps'], base.bitrateKbps, 150, 12000),
  );
}

abstract interface class ReadOnlyScreenCapture {
  ScreenFrameSize get size;
  Future<ReadOnlyScreenFrame?> nextFrame();
  Future<void> close();
}

typedef StartReadOnlyScreenCapture = Future<ReadOnlyScreenCapture> Function(
  ScreenViewingDisplay display,
  Future<void> revoked,
  ScreenCaptureProfile profile,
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

typedef PrepareVirtualScreen = Future<ScreenVirtualDisplayLease?> Function(
  bool Function() isCurrent,
);

/// The managed output selected by this stream and its local release operation.
class ScreenVirtualDisplayLease {
  const ScreenVirtualDisplayLease(this.display, this.release);

  final ScreenViewingDisplay display;
  final Future<void> Function({required bool immediate}) release;
}

/// The BaoCode screen handshake for one desktop-approved capture target.
class ReadOnlyScreen {
  ReadOnlyScreen(
    this.displays,
    this.authorization,
    this.startCapture, {
    this.listModes,
    this.startControl,
    this.canPrepareVirtualDisplay,
    this.prepareVirtualDisplay,
  });

  final ValueListenable<List<ScreenViewingDisplay>> displays;
  final ScreenViewingAuthorization authorization;
  final StartReadOnlyScreenCapture startCapture;
  final ListScreenModes? listModes;
  final StartScreenControl? startControl;
  final bool Function()? canPrepareVirtualDisplay;
  final PrepareVirtualScreen? prepareVirtualDisplay;
  bool _automaticVirtualDisplay = true;
  int _virtualDisplayGeneration = 0;
  int _controlGeneration = 0;
  ScreenViewingRequest? _virtualDisplayTicket;
  final _ids = Map<ScreenViewingDisplay, int>.identity();
  int _nextId = 1;
  bool _enabled = false;
  int _enableGeneration = 0;
  bool _busy = false;
  final _cleanup = <Future<void>>{};
  int? _viewingTarget;
  void Function()? _onControlChanged;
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

  void setAutomaticVirtualDisplay(bool value) {
    if (_automaticVirtualDisplay == value) return;
    _automaticVirtualDisplay = value;
    _virtualDisplayGeneration++;
    if (_virtualDisplayTicket case final ticket? when !value) {
      authorization.invalidate(ticket);
    }
  }

  void setControlEnabled(bool value) {
    _controlEnabled = value && enabled && supportsControl;
    _controlGeneration++;
    if (authorization.current case final request?
        when request.control && !_controlEnabled) {
      authorization.invalidate(request);
    }
    _onControlChanged?.call();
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
    final display = _target(
      wanted ?? (viewing ? _viewingTarget : null),
      preview: true,
    );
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

  MapEntry<ScreenViewingDisplay, int> _target(
    Object? wanted, {
    bool preview = false,
  }) {
    _refreshIds();
    final first = _ids.entries.firstOrNull;
    if (first != null) {
      final selection = preview && wanted == 'active' ? _viewingTarget : wanted;
      if (selection == null) return first;
      final id = preview && selection is String
          ? int.tryParse(selection, radix: 10)
          : selection;
      if (id is int) {
        final target = _ids.entries
            .where((entry) => entry.value == id)
            .firstOrNull;
        if (target != null) return target;
        // A phone can retry a retired RDP ID after the same console reconnects.
        // Only a lone RDP target is unambiguous. Opening it still requires a
        // new session bound to the current target and connection.
        if (preview &&
            id > 0 &&
            id < _nextId &&
            displays.value.length == 1 &&
            first.key.isRdp) {
          return first;
        }
      }
    }
    throw const LinkRemoteException('notFound', 'Display is unavailable');
  }

  Future<Map<String, Object?>> open(
    Map<String, Object?> params,
    LinkChannel channel,
    ScreenViewingRequest? Function(ScreenViewingDisplay, bool control)
    request, {
    required bool Function() isPaired,
    Future<void> Function()? refreshDisplays,
  }) async {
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
    final wanted = params['displayId'] ?? params['display'];
    final enableGeneration = _enableGeneration;
    final controlGeneration = _controlGeneration;
    final virtualDisplayGeneration = _virtualDisplayGeneration;
    bool isCurrent() =>
        enabled &&
        enableGeneration == _enableGeneration &&
        (!control ||
            (controlEnabled && controlGeneration == _controlGeneration)) &&
        !channel.isClosed &&
        isPaired();
    bool canPrepare() =>
        isCurrent() &&
        _automaticVirtualDisplay &&
        virtualDisplayGeneration == _virtualDisplayGeneration;

    _busy = true;
    final settled = Completer<void>();
    _cleanup.add(settled.future);
    ScreenVirtualDisplayLease? lease;
    Future<void>? cleanup;
    Future<void> finishCleanup({required bool immediate}) {
      return cleanup ??= () async {
        try {
          if (lease case final active?) {
            await active.release(immediate: immediate);
          }
        } finally {
          _virtualDisplayTicket = null;
          _busy = false;
          _cleanup.remove(settled.future);
          settled.complete();
        }
      }();
    }

    var openedOnDisplay = false;
    try {
      if (displays.value.isEmpty && refreshDisplays != null && isCurrent()) {
        await refreshDisplays();
      }
      if (displays.value.isEmpty &&
          (wanted == null || wanted == 'active') &&
          canPrepare() &&
          canPrepareVirtualDisplay?.call() == true) {
        if (prepareVirtualDisplay case final prepare?) {
          lease = await prepare(canPrepare);
        }
      }
      if (!isCurrent() || (lease != null && !canPrepare())) {
        throw const LinkRemoteException('cancelled', 'Screen request ended');
      }
      if (displays.value.isEmpty) {
        throw const LinkRemoteException('noDisplay', 'No displays available');
      }
      final MapEntry<ScreenViewingDisplay, int> target;
      if (lease case final active?) {
        _refreshIds();
        final id = _ids[active.display];
        if (id == null || displays.value.length != 1) {
          throw const LinkRemoteException(
            'noDisplay',
            'Virtual display is unavailable',
          );
        }
        target = MapEntry(active.display, id);
      } else {
        target = _target(wanted, preview: !control);
      }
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
      if (lease != null) _virtualDisplayTicket = ticket;
      openedOnDisplay = true;
      return await _openOnDisplay(
        params,
        channel,
        target,
        ticket,
        control,
        finishCleanup,
        virtualDisplay: lease != null,
      );
    } finally {
      if (!openedOnDisplay) await finishCleanup(immediate: true);
    }
  }

  Future<Map<String, Object?>> _openOnDisplay(
    Map<String, Object?> params,
    LinkChannel channel,
    MapEntry<ScreenViewingDisplay, int> target,
    ScreenViewingRequest ticket,
    bool control,
    Future<void> Function({required bool immediate}) finishCleanup, {
    required bool virtualDisplay,
  }) async {
    bool allowed() =>
        enabled &&
        (!ticket.control || controlEnabled) &&
        !channel.isClosed &&
        authorization.isAllowed(ticket);
    String? endedBy;
    void revoke([String? reason]) {
      endedBy ??= reason;
      authorization.invalidate(ticket);
    }

    var sent = 0;
    var receivedStreamError = false;
    var peerEndedNormally = false;
    var sentInitialFrame = false;
    unawaited(
      channel.done.then((_) {
        peerEndedNormally =
            sentInitialFrame &&
            !receivedStreamError &&
            authorization.isAllowed(ticket);
        revoke('channel closed');
      }),
    );
    bool canControlTarget() => controlEnabled && !target.key.viewOnly;
    var controlRequested = control;
    var requestedControlGeneration = _controlGeneration;
    var acknowledged = 0;
    var inputAck = 1;
    ({int width, int height, Completer<bool> reply})? pendingMode;
    void completeMode(bool switched) {
      final mode = pendingMode;
      pendingMode = null;
      mode?.reply.complete(switched);
    }

    final clock = Stopwatch()..start();
    var profile = _captureProfile(
      params,
      control
          ? (maxWidth: 1600, maxHeight: 1600, fps: 30, bitrateKbps: 3000)
          : (maxWidth: 640, maxHeight: 360, fps: 15, bitrateKbps: 1000),
    );
    var requestedProfile = profile;
    var keyframeRequested = false;
    ScreenControlSession? controller;
    var yieldGeneration = 0;
    var statusDirty = false;
    void onLocalInput() {
      yieldGeneration++;
      statusDirty = true;
    }

    void attachControl(ScreenControlSession input) {
      controller = input;
      input.localInputActive.addListener(onLocalInput);
      unawaited(
        input.ended.then((_) {
          if (identical(controller, input)) revoke('native controller ended');
        }),
      );
    }

    Future<void>? closingControl;
    Future<void> closeControl() async {
      final input = controller;
      if (input == null) {
        await closingControl;
        return;
      }
      controller = null;
      input.localInputActive.removeListener(onLocalInput);
      await (closingControl = input.close());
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
    var queuedMoves = 0;
    var clipboardBusy = false;
    void onPacket(Uint8List bytes) {
      if (!allowed() || bytes.isEmpty) return;
      if (bytes[0] == 0x11 && bytes.length <= 1024) {
        try {
          final config = jsonDecode(
            utf8.decode(Uint8List.sublistView(bytes, 1)),
          );
          if (config is Map<String, Object?>) {
            // The stream can change mode only for its original display.
            final requestedDisplay = config['displayId'];
            if (requestedDisplay == null || requestedDisplay == target.value) {
              if (config['mode'] == 'preview') {
                controlRequested = false;
                yieldGeneration++;
              } else if (config['mode'] == 'control' && canControlTarget()) {
                controlRequested = true;
                requestedControlGeneration = _controlGeneration;
              }
            }
            requestedProfile = _captureProfile(config, requestedProfile);
            keyframeRequested |= config['forceIdr'] == true;
          }
        } on FormatException {
          // Ignore malformed configuration messages.
        }
        return;
      }
      if (bytes[0] == 0x12 && bytes.length == 9) {
        final sequence = ByteData.sublistView(bytes)
            .getUint32(1, Endian.little);
        if (sequence > acknowledged && sequence <= sent) {
          acknowledged = sequence;
        }
      }
      final input = controller;
      if (input == null ||
          !ticket.control ||
          !controlRequested ||
          clipboardBusy ||
          input.localInputActive.value ||
          pendingMode != null ||
          acknowledged < inputAck ||
          bytes[0] != 0x10 ||
          bytes.length < 3 ||
          bytes.length > 4100) {
        return;
      }
      // Pointer motion is replaceable under load. Keep queue space for
      // button transitions, wheel and keyboard events.
      final isMove = bytes.length == 12 && (bytes[1] == 1 || bytes[1] == 2);
      if (isMove && (queuedMoves >= 8 || queued >= 32)) return;
      if (queued >= 32) {
        revoke('input queue full');
        return;
      }
      queued++;
      if (isMove) queuedMoves++;
      final generation = yieldGeneration;
      inputTail = inputTail.then((_) async {
        try {
          if (allowed() &&
              ticket.control &&
              controlRequested &&
              identical(controller, input) &&
              !clipboardBusy &&
              pendingMode == null &&
              acknowledged >= inputAck &&
              generation == yieldGeneration &&
              !input.localInputActive.value) {
            await input.send(bytes).timeout(const Duration(seconds: 2));
          }
        } on TimeoutException {
          revoke('native input timed out');
        } on Object {
          revoke('native input failed');
        } finally {
          queued--;
          if (isMove) queuedMoves--;
        }
      });
    }

    Future<ReadOnlyScreenCapture?>? starting;
    ReadOnlyScreenCapture? capture;
    var handedOff = false;
    try {
      channel.incoming.listen(
        onPacket,
        onError: (Object error) {
          // The in-memory transport and Iroh report the peer's normal reset
          // differently. Other read errors must not defer releasing the device.
          if (error case LinkClosedException(:final reason)
              when reason == 'reset by peer' ||
                  reason == 'stream reset by peer: error 0') {
            return;
          }
          receivedStreamError = true;
          revoke('channel read failed');
        },
      );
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
        starting = startCapture(target.key, ticket.ended, profile).then((
          result,
        ) async {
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
              attachControl(input);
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
      ReadOnlyScreenFrame? initialFrame;
      if (virtualDisplay && captures != null && allowed()) {
        const budget = Duration(seconds: 3);
        final elapsed = Stopwatch()..start();
        try {
          while (allowed() && elapsed.elapsed < budget) {
            final frame = await Future.any([
              captures.nextFrame(),
              ticket.ended.then<ReadOnlyScreenFrame?>((_) => null),
            ]).timeout(budget - elapsed.elapsed);
            if (!allowed()) break;
            if (frame != null) {
              if (frame.bytes.isEmpty ||
                  frame.bytes.length > maxScreenFrameBytes) {
                break;
              }
              if ((frame.flags & 3) == 3) {
                initialFrame = frame;
                break;
              }
            }
            await Future<void>.delayed(
              Duration(milliseconds: 1000 ~/ profile.fps),
            );
          }
        } on Object {
          // A capture that fails before the first frame cannot hold a lease.
        }
        if (allowed() && initialFrame == null) {
          throw const LinkRemoteException(
            'noDisplay',
            'Virtual display did not produce a keyframe',
          );
        }
      }
      if (captures == null ||
          !allowed() ||
          !authorization.markViewing(ticket)) {
        throw const LinkRemoteException(
          'cancelled',
          'Desktop ended screen viewing',
        );
      }
      _viewingTarget = target.value;
      Map<String, Object?> description() => {
        'canControl': canControlTarget(),
        'mode': ticket.control ? 'control' : 'preview',
        'activeDisplay': target.value,
        'displays': _targets,
      };
      final stopChannel = ticket.ended.then((_) => channel.close());
      _onControlChanged = () => statusDirty = true;
      Future<void> sendStatus() {
        statusDirty = false;
        return channel
            .send(
              Uint8List.fromList([
                0x02,
                ...utf8.encode(
                  jsonEncode({
                    ...description(),
                    'locked': false,
                    if (controller case final input?)
                      'localInputActive': input.localInputActive.value,
                  }),
                ),
              ]),
            )
            .timeout(const Duration(seconds: 5));
      }

      bool readyForControl() =>
          allowed() &&
          ticket.control &&
          controlRequested &&
          pendingMode == null &&
          acknowledged >= inputAck;
      {
        bool readyForClipboard(ScreenControlSession input) =>
            readyForControl() && identical(input, controller);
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
          final input = controller;
          if (input == null ||
              !readyForClipboard(input) ||
              input.localInputActive.value) {
            throw clipboardUnavailable;
          }
          // Drain an in-flight input and discard queued input before showing
          // a button the remote user must never be able to operate.
          clipboardBusy = true;
          yieldGeneration++;
          try {
            await inputTail;
            if (!readyForClipboard(input) || input.localInputActive.value) {
              throw clipboardUnavailable;
            }
            final prompt = authorization.requestClipboard(
              ticket,
              write: writeText != null,
              localInputActive: input.localInputActive,
            );
            if (prompt == null) throw clipboardUnavailable;
            final approved = await prompt.decision;
            if (!readyForClipboard(input)) throw clipboardUnavailable;
            if (!approved) {
              throw const LinkRemoteException(
                'denied',
                'Desktop did not approve clipboard access',
              );
            }
            if (writeText != null) {
              await Clipboard.setData(ClipboardData(text: writeText));
              if (!readyForClipboard(input)) throw clipboardUnavailable;
              return {'ok': true, 'pasted': false};
            }
            final text =
                (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
            if (!readyForClipboard(input)) throw clipboardUnavailable;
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
          final input = controller;
          if (input == null ||
              !readyForControl() ||
              clipboardBusy ||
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
        Future<void>? startingControl;
        Future<ReadOnlyScreenCapture?>? restarting;
        var needsKeyframe = true;
        var timestampOffset = 0;
        var lastQualityRestart = -1000;
        Future<bool> restartVideo() async {
          inputAck = sent + 1;
          yieldGeneration++;
          await video.close();
          if (!allowed()) return false;
          var waitingForVideo = true;
          try {
            restarting = startCapture(target.key, ticket.ended, profile).then((
              next,
            ) async {
              if (!waitingForVideo || !allowed()) {
                await next.close();
                return null;
              }
              return video = next;
            });
            final next = await Future.any<ReadOnlyScreenCapture?>([
              restarting!,
              ticket.ended.then((_) => null),
            ]).timeout(const Duration(seconds: 8));
            if (next == null || !allowed()) return false;
          } finally {
            waitingForVideo = false;
          }
          initialFrame = null;
          needsKeyframe = true;
          timestampOffset = clock.elapsedMilliseconds;
          statusDirty = true;
          return true;
        }

        try {
          await sendStatus();
          while (allowed()) {
            await Future<void>.delayed(
              Duration(milliseconds: 1000 ~/ profile.fps),
            );
            if (!allowed()) break;
            final wasControlling = ticket.control;
            if (controlRequested != wasControlling) {
              if (controlRequested) {
                final generation = requestedControlGeneration;
                bool current() =>
                    allowed() &&
                    controlRequested &&
                    canControlTarget() &&
                    generation == _controlGeneration;
                if (current()) {
                  var waitingForControl = true;
                  try {
                    startingControl =
                        startControl!(
                          target.key,
                          target.value,
                          ticket.ended,
                        ).then((input) async {
                          if (!waitingForControl ||
                              !current() ||
                              !authorization.setControl(ticket, true)) {
                            await input.close();
                            return;
                          }
                          inputAck = sent + 1;
                          attachControl(input);
                        });
                    await Future.any([startingControl, ticket.ended])
                        .timeout(const Duration(seconds: 8));
                  } on TimeoutException {
                    // End the grant before another controller can be opened.
                    break;
                  } on Object {
                    // A failed controller startup leaves the preview usable.
                  } finally {
                    waitingForControl = false;
                  }
                }
                if (!ticket.control &&
                    generation == requestedControlGeneration) {
                  controlRequested = false;
                }
              } else {
                completeMode(false);
                final closing = closeControl();
                if (!authorization.setControl(ticket, false)) break;
                await closing;
              }
              statusDirty = true;
              if (!allowed()) break;
            }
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
              if (switched && !await restartVideo()) break;
              completeMode(switched);
            }
            if (ticket.control != wasControlling ||
                ((requestedProfile != profile || keyframeRequested) &&
                    !needsKeyframe &&
                    clock.elapsedMilliseconds - lastQualityRestart >= 1000)) {
              profile = requestedProfile;
              keyframeRequested = false;
              lastQualityRestart = clock.elapsedMilliseconds;
              if (!await restartVideo()) break;
            }
            if (statusDirty) await sendStatus();
            if (!allowed()) break;
            final frame =
                initialFrame ??
                await video.nextFrame().timeout(const Duration(seconds: 3));
            initialFrame = null;
            if (!allowed()) break;
            if (frame == null) continue;
            if (frame.bytes.isEmpty ||
                frame.bytes.length > maxScreenFrameBytes) {
              break;
            }
            if (needsKeyframe && (frame.flags & 3) != 3) continue;
            needsKeyframe = false;
            // Await each write for backpressure. Decode ACKs gate input only.
            await channel
                .send(
                  _packet(
                    ++sent,
                    target.value,
                    frame,
                    ticket.control,
                    video.size,
                    timestampOffset,
                  ),
                )
                .timeout(const Duration(seconds: 5));
            sentInitialFrame = true;
          }
        } on Object {
          // A failed read or write ends the session.
          endedBy ??= 'capture or send failed';
          peerEndedNormally = false;
        } finally {
          final releaseImmediately = !peerEndedNormally;
          EventLog.current?.record('screen', endedBy ?? 'stream stopped');
          revoke();
          _changeResolution = null;
          _useClipboard = null;
          _onControlChanged = null;
          _viewingTarget = null;
          completeMode(false);
          try {
            await Future.wait([
              stopChannel,
              video.close(),
              closeControl(),
              if (startingControl != null)
                startingControl.then<void>((_) {}, onError: (Object _) {}),
              if (restarting != null)
                restarting!.then<void>((_) {}, onError: (Object _) {}),
            ]);
          } finally {
            await finishCleanup(immediate: releaseImmediately);
          }
        }
      }

      handedOff = true;
      unawaited(send().catchError((Object _) {}));
      return {
        ...description(),
        'ok': true,
        'codec': 'h264',
        'width': captures.size.width,
        'height': captures.size.height,
        'permissions': _permissions(canControlTarget()),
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
          // A revoked startup can return after this channel has already ended.
          // Keep the lease and exit barrier until the resulting helper closes.
          if (capture == null && starting != null) {
            unawaited(
              starting
                  .then<void>((_) {}, onError: (Object _) {})
                  .whenComplete(() => finishCleanup(immediate: true))
                  .catchError((Object _) {}),
            );
          } else {
            await finishCleanup(immediate: true);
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
    ScreenFrameSize size,
    int timestampOffset,
  ) {
    final packet = Uint8List(16 + frame.bytes.length);
    ByteData.sublistView(packet)
      ..setUint8(0, 0x01)
      ..setUint32(1, sequence, Endian.little)
      ..setUint32(5, frame.timestampMs + timestampOffset, Endian.little)
      ..setUint8(9, (frame.flags & 3) | (control ? 4 : 0))
      ..setUint16(10, size.width, Endian.little)
      ..setUint16(12, size.height, Endian.little)
      ..setUint16(14, target, Endian.little);
    packet.setRange(16, packet.length, frame.bytes);
    return packet;
  }
}
