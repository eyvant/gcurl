// GetDoubleClickTime from user32 on Windows (no plugin needed); a 500 ms default elsewhere.

import 'dart:ffi';
import 'dart:io' show Platform;

const _fallback = Duration(milliseconds: 500);

typedef _GetDoubleClickTimeN = Uint32 Function();
typedef _GetDoubleClickTimeD = int Function();

_GetDoubleClickTimeD? _get;
bool _tried = false;

Duration doubleClickTime() {
  if (!Platform.isWindows) return _fallback;
  if (!_tried) {
    _tried = true;
    try {
      _get = DynamicLibrary.open('user32.dll')
          .lookupFunction<_GetDoubleClickTimeN, _GetDoubleClickTimeD>(
            'GetDoubleClickTime',
          );
    } catch (_) {
      // Best effort: without the export the default still gives working double clicks.
    }
  }
  final ms = _get?.call() ?? 0;
  return ms > 0 ? Duration(milliseconds: ms) : _fallback;
}
