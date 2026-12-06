part of 'event_log.dart';

/// Windows' Dart FileMode.append seeks only once, at open. The runner can
/// write an exit line at any time, so every write must target EOF in the OS.
class _WindowsEventFile {
  _WindowsEventFile(String path) : _handle = _openEventFile(path);

  final int _handle;

  int get length => _withMemory(sizeOf<Int64>(), (buffer) {
    final size = buffer.cast<Int64>();
    if (_getFileSizeEx(_handle, size) == 0) {
      throw const FileSystemException('Could not size the event log');
    }
    return size.value;
  });

  void append(List<int> bytes) {
    final headerSize = sizeOf<_Overlapped>() + sizeOf<Uint32>();
    _withMemory(headerSize + bytes.length, (buffer) {
      final offset = buffer.cast<_Overlapped>();
      final written = (buffer + sizeOf<_Overlapped>()).cast<Uint32>();
      final data = buffer + headerSize;
      offset.ref
        ..offset = 0xffffffff
        ..offsetHigh = 0xffffffff;
      data.asTypedList(bytes.length).setAll(0, bytes);
      // A synchronous handle and the special EOF offset give us a single
      // append, with no seek or file cursor shared with any other write.
      if (_writeFile(_handle, data, bytes.length, written, offset) == 0 ||
          written.value != bytes.length) {
        throw const FileSystemException('Could not append to the event log');
      }
    });
  }

  void flush() => _flushFileBuffers(_handle);

  void close() => _closeHandle(_handle);
}

int _openEventFile(String path) {
  var absolute = p.normalize(p.absolute(path));
  if (absolute.length >= 260 && !absolute.startsWith(r'\\?\')) {
    absolute = absolute.startsWith(r'\\')
        ? r'\\?\UNC\' + absolute.substring(2)
        : r'\\?\' + absolute;
  }
  return _withMemory((absolute.length + 1) * sizeOf<Uint16>(), (buffer) {
    final wide = buffer.cast<Uint16>();
    wide.asTypedList(absolute.length).setAll(0, absolute.codeUnits);
    // Match crash_report.cpp. Deny deletion while either writer has this
    // file open, so an in-progress exit write cannot follow a rename.
    final handle = _createFileW(
      wide,
      0x40000000, // GENERIC_WRITE, required by FlushFileBuffers.
      3, // FILE_SHARE_READ | FILE_SHARE_WRITE.
      nullptr,
      4, // OPEN_ALWAYS.
      0x80, // FILE_ATTRIBUTE_NORMAL (a synchronous file handle).
      0,
    );
    if (handle == -1) {
      throw FileSystemException('Could not open the event log', path);
    }
    return handle;
  });
}

T _withMemory<T>(int bytes, T Function(Pointer<Uint8>) use) {
  final buffer = _localAlloc(0x40, bytes); // LMEM_ZEROINIT.
  if (buffer == nullptr) {
    throw const FileSystemException('Could not allocate event log memory');
  }
  try {
    return use(buffer);
  } finally {
    _localFree(buffer);
  }
}

final class _Overlapped extends Struct {
  @UintPtr()
  external int internal;

  @UintPtr()
  external int internalHigh;

  @Uint32()
  external int offset;

  @Uint32()
  external int offsetHigh;

  @IntPtr()
  external int event;
}

final _kernel32 = DynamicLibrary.open('kernel32.dll');
final _createFileW = _kernel32
    .lookupFunction<
      IntPtr Function(
        Pointer<Uint16>,
        Uint32,
        Uint32,
        Pointer<Void>,
        Uint32,
        Uint32,
        IntPtr,
      ),
      int Function(Pointer<Uint16>, int, int, Pointer<Void>, int, int, int)
    >('CreateFileW');
final _writeFile = _kernel32
    .lookupFunction<
      Int32 Function(
        IntPtr,
        Pointer<Uint8>,
        Uint32,
        Pointer<Uint32>,
        Pointer<_Overlapped>,
      ),
      int Function(
        int,
        Pointer<Uint8>,
        int,
        Pointer<Uint32>,
        Pointer<_Overlapped>,
      )
    >('WriteFile');
final _getFileSizeEx = _kernel32
    .lookupFunction<
      Int32 Function(IntPtr, Pointer<Int64>),
      int Function(int, Pointer<Int64>)
    >('GetFileSizeEx');
final _flushFileBuffers = _kernel32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
      'FlushFileBuffers',
    );
final _closeHandle = _kernel32
    .lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');
final _localAlloc = _kernel32
    .lookupFunction<
      Pointer<Uint8> Function(Uint32, UintPtr),
      Pointer<Uint8> Function(int, int)
    >('LocalAlloc');
final _localFree = _kernel32
    .lookupFunction<
      Pointer<Uint8> Function(Pointer<Uint8>),
      Pointer<Uint8> Function(Pointer<Uint8>)
    >('LocalFree');
