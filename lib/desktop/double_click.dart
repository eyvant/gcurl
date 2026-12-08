import 'double_click_stub.dart'
    if (dart.library.ffi) 'double_click_io.dart'
    as impl;

/// Longest gap between two clicks that still counts as a double click: the system setting on
/// Windows (GetDoubleClickTime, so a change in Control Panel applies at once), 500 ms elsewhere.
/// Flutter's own double-tap recognizer uses a fixed 300 ms and delays every single tap by it,
/// so double clicks are timed by hand against this instead.
Duration doubleClickTime() => impl.doubleClickTime();
