import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'read_only_screen.dart';
import 'screen_viewing_authorization.dart';
import 'windows_screen_inventory.dart';

Future<ReadOnlyScreenCapture> startWindowsScreenCapture(
  ScreenViewingDisplay display,
  Future<void> revoked,
  ScreenCaptureProfile profile,
) async {
  if (!Platform.isWindows || display is! WindowsScreenDisplay) {
    throw UnsupportedError('Windows screen capture');
  }
  final process = await Process.start(
    p.join(p.dirname(Platform.resolvedExecutable), 'nexus-screen-preview.exe'),
    [
      display.source,
      display.target,
      '${profile.maxWidth}',
      '${profile.maxHeight}',
      '${profile.fps}',
      '${profile.bitrateKbps}',
    ],
  );
  final capture = _Capture(process);
  unawaited(revoked.then((_) => capture.close()));
  try {
    final ready = await capture.read(12).timeout(const Duration(seconds: 7));
    final header = ByteData.sublistView(ready);
    final width = header.getUint32(4, Endian.little);
    final height = header.getUint32(8, Endian.little);
    if (String.fromCharCodes(ready.take(4)) != 'NSP2' ||
        width < 2 ||
        width > profile.maxWidth ||
        width.isOdd ||
        height < 2 ||
        height > profile.maxHeight ||
        height.isOdd) {
      throw const FormatException('Invalid capture header');
    }
    capture.size = (width: width, height: height);
    return capture;
  } on Object {
    await capture.close();
    rethrow;
  }
}

class _Capture implements ReadOnlyScreenCapture {
  _Capture(this._process) : _output = StreamIterator(_process.stdout) {
    unawaited(_process.stderr.drain<void>());
    unawaited(_process.stdin.done.then<void>((_) {}, onError: (Object _) {}));
  }

  @override
  late final ScreenFrameSize size;

  final Process _process;
  final StreamIterator<List<int>> _output;
  List<int> _chunk = const [];
  int _offset = 0;
  Future<void>? _closing;

  Future<Uint8List> read(int length) async {
    final bytes = Uint8List(length);
    var received = 0;
    while (received < length) {
      if (_offset == _chunk.length) {
        if (!await _output.moveNext()) throw StateError('Capture ended');
        _chunk = _output.current;
        _offset = 0;
      }
      final available = _chunk.length - _offset;
      final remaining = length - received;
      final count = available < remaining ? available : remaining;
      bytes.setRange(received, received + count, _chunk, _offset);
      received += count;
      _offset += count;
    }
    return bytes;
  }

  @override
  Future<ReadOnlyScreenFrame?> nextFrame() async {
    _process.stdin.add(const [1]);
    await _process.stdin.flush();
    final length = ByteData.sublistView(await read(4))
        .getUint32(0, Endian.little);
    if (length == 0) return null;
    if (length > maxScreenFrameBytes) {
      throw const FormatException('Frame is too large');
    }
    final header = ByteData.sublistView(await read(5));
    return ReadOnlyScreenFrame(
      await read(length),
      header.getUint32(0, Endian.little),
      header.getUint8(4),
    );
  }

  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _process.kill();
    await _output.cancel();
    await _process.exitCode;
    try {
      await _process.stdin.close();
    } on Object {
      // The child may already have closed its pipe.
    }
  }
}
