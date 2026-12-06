import 'read_only_screen.dart';
import 'screen_viewing_authorization.dart';

Future<ReadOnlyScreenCapture> startWindowsScreenCapture(
  ScreenViewingDisplay display,
  Future<void> revoked,
) async => throw UnsupportedError('Windows screen capture');
