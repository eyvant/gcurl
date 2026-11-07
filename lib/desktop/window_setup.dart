import 'window_setup_stub.dart'
    if (dart.library.io) 'window_setup_io.dart' as impl;

/// Sizes and positions the desktop window (first launch: centred, scaled to
/// the screen; later launches: the remembered bounds) and keeps remembering
/// it. No-op on web and mobile.
Future<void> setupWindow() => impl.setupWindow();
