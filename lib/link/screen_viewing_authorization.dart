import 'dart:async';

import 'package:flutter/foundation.dart';

enum ScreenViewingPhase { pending, starting, viewing }

/// One display in the local capture provider's current inventory. The provider
/// must replace the object if the target changes, even if its label is reused.
class ScreenViewingDisplay {
  ScreenViewingDisplay(this.label, {this.viewOnly = false, this.isRdp = false});

  final String label;
  final bool viewOnly;
  final bool isRdp;
}

/// A single use grant, identified by this object rather than by device name.
class ScreenViewingRequest {
  ScreenViewingRequest._(
    this.device,
    this.display,
    this._control,
    this._isValid,
    this._canControl,
  ) : _deadline = DateTime.now().add(ScreenViewingAuthorization._timeout);

  final String device;
  final String display;
  bool _control;
  bool get control => _control;
  final bool Function() _isValid;
  final bool Function()? _canControl;
  final DateTime _deadline;
  final _decision = Completer<bool>();
  final _ended = Completer<void>();
  ScreenViewingPhase _phase = ScreenViewingPhase.pending;

  ScreenViewingPhase get phase => _phase;
  Future<bool> get decision => _decision.future;
  Future<void> get ended => _ended.future;
}

class ScreenClipboardRequest {
  ScreenClipboardRequest._(this._owner, this.write, this.localInputActive);

  final ScreenViewingRequest _owner;
  final bool write;
  final ValueListenable<bool> localInputActive;
  final _decision = Completer<bool>();
  Future<bool> get decision => _decision.future;
}

/// Desktop consent only: no transport, capture, or persistent permission.
class ScreenViewingAuthorization extends ChangeNotifier {
  static const _timeout = Duration(seconds: 30);
  ScreenViewingRequest? _current;
  Timer? _expiry;
  ScreenClipboardRequest? _clipboard;
  Timer? _clipboardExpiry;
  bool _disposed = false;

  ScreenViewingRequest? get current => _current;
  ScreenClipboardRequest? get clipboard => _clipboard;

  ScreenClipboardRequest? requestClipboard(
    ScreenViewingRequest owner, {
    required bool write,
    required ValueListenable<bool> localInputActive,
  }) {
    if (_clipboard != null ||
        !owner.control ||
        owner.phase != ScreenViewingPhase.viewing ||
        !isAllowed(owner)) {
      return null;
    }
    final request = _clipboard = ScreenClipboardRequest._(
      owner,
      write,
      localInputActive,
    );
    _clipboardExpiry = Timer(
      const Duration(seconds: 20),
      () => decideClipboard(request, false),
    );
    notifyListeners();
    return request;
  }

  void decideClipboard(ScreenClipboardRequest request, bool approved) {
    if (!identical(request, _clipboard)) return;
    if (approved && !request.localInputActive.value) return;
    _clearClipboard(approved && isAllowed(request._owner));
    notifyListeners();
  }

  void _clearClipboard(bool approved) {
    _clipboardExpiry?.cancel();
    _clipboardExpiry = null;
    final request = _clipboard;
    _clipboard = null;
    request?._decision.complete(approved);
  }

  /// The caller must validate the exact connection, request and display in
  /// [isValid], and invalidate this ticket when any of them is lost.
  ScreenViewingRequest? request({
    required String device,
    required String display,
    required bool Function() isValid,
    bool control = false,
    bool Function()? canControl,
    bool autoApprove = false,
  }) {
    if (_disposed || _current != null || !isValid()) return null;
    if (control && canControl?.call() == false) return null;
    if (device.trim().isEmpty || display.trim().isEmpty) return null;
    final request = _current = ScreenViewingRequest._(
      device,
      display,
      control,
      isValid,
      canControl,
    );
    _expiry = Timer(_timeout, () => invalidate(request));
    if (autoApprove) {
      approve(request);
    } else {
      notifyListeners();
    }
    return request;
  }

  bool _valid(ScreenViewingRequest request) =>
      identical(request, _current) &&
      (request.phase == ScreenViewingPhase.viewing ||
          DateTime.now().isBefore(request._deadline)) &&
      request._isValid() &&
      (!request.control || request._canControl?.call() != false);

  /// Changes the mode of the same connection and display grant.
  bool setControl(ScreenViewingRequest request, bool value) {
    if (request.phase != ScreenViewingPhase.viewing ||
        !isAllowed(request) ||
        (value && request._canControl?.call() != true)) {
      return false;
    }
    if (request.control == value) return true;
    request._control = value;
    if (!value) _clearClipboard(false);
    notifyListeners();
    return true;
  }

  /// Check again before starting capture and before sending anything.
  bool isAllowed(ScreenViewingRequest request) =>
      request.phase != ScreenViewingPhase.pending && _valid(request);

  void approve(ScreenViewingRequest request) {
    if (!identical(request, _current) ||
        request.phase != ScreenViewingPhase.pending) {
      return;
    }
    if (!_valid(request)) {
      invalidate(request);
      return;
    }
    request._phase = ScreenViewingPhase.starting;
    request._decision.complete(true);
    notifyListeners();
  }

  void deny(ScreenViewingRequest request) {
    if (request.phase == ScreenViewingPhase.pending) invalidate(request);
  }

  /// Only the caller can report that viewing has actually started.
  bool markViewing(ScreenViewingRequest request) {
    if (!identical(request, _current) ||
        request.phase != ScreenViewingPhase.starting) {
      return false;
    }
    if (!isAllowed(request)) {
      invalidate(request);
      return false;
    }
    _expiry?.cancel();
    request._phase = ScreenViewingPhase.viewing;
    notifyListeners();
    return true;
  }

  void invalidate(ScreenViewingRequest request) {
    if (!identical(request, _current)) return;
    _clear(request);
    notifyListeners();
  }

  void _clear(ScreenViewingRequest request) {
    _current = null;
    _clearClipboard(false);
    _expiry?.cancel();
    _expiry = null;
    if (!request._decision.isCompleted) request._decision.complete(false);
    request._ended.complete();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_current case final request?) _clear(request);
    super.dispose();
  }
}
