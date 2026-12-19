import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool _listenersAttached = false;
bool _blockActive = false;

late final JSFunction _contextMenuHandler = ((web.Event event) {
  if (_blockActive) {
    event.preventDefault();
  }
}).toJS;

late final JSFunction _dragStartHandler = ((web.Event event) {
  if (_blockActive) {
    event.preventDefault();
  }
}).toJS;

late final JSFunction _keyDownHandler = ((web.KeyboardEvent event) {
  if (!_blockActive) return;
  final key = event.key.toLowerCase();
  final metaOrCtrl = event.ctrlKey || event.metaKey;
  if (key == 'printscreen' ||
      (metaOrCtrl && (key == 's' || key == 'p')) ||
      (metaOrCtrl && event.shiftKey && (key == 's' || key == 'i'))) {
    event.preventDefault();
  }
}).toJS;

/// Enables or disables web-level screenshot, right-click, drag, and save
/// deterrents controlled by the Super Admin security switch.
void setWebCaptureBlocked(bool blocked) {
  _blockActive = blocked;
  final body = web.document.body;
  if (body != null) {
    body.style.userSelect = blocked ? 'none' : '';
    body.style.setProperty('-webkit-user-select', blocked ? 'none' : '');
  }
  if (!_listenersAttached) {
    _listenersAttached = true;
    web.document.addEventListener('contextmenu', _contextMenuHandler);
    web.document.addEventListener('dragstart', _dragStartHandler);
    web.window.addEventListener('keydown', _keyDownHandler);
  }
}
