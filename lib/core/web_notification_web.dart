import 'dart:js_interop';

@JS('Notification.permission')
external JSString get _notificationPermission;

@JS('Notification.requestPermission')
external JSPromise<JSString> _requestPermission();

@JS('Notification')
extension type _JsNotification._(JSObject _) implements JSObject {
  external factory _JsNotification(JSString title, _NotificationOptions options);
}

extension type _NotificationOptions._(JSObject _) implements JSObject {
  external factory _NotificationOptions({JSString body});
}

Future<void> requestWebNotificationPermission() async {
  try {
    if (_notificationPermission.toDart == 'default') {
      await _requestPermission().toDart;
    }
  } catch (_) {
    // Browser may not support the Notification API or block prompts.
  }
}

void showWebNotification(String title, String body) {
  try {
    if (_notificationPermission.toDart == 'granted') {
      _JsNotification(
        title.toJS,
        _NotificationOptions(body: body.toJS),
      );
    }
  } catch (_) {
    // Silently skip if browser blocks Notification construction.
  }
}
