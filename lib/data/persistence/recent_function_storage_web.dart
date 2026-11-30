import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window.localStorage')
external JSObject get _localStorage;

const _storageKey = 'gridsheet.recentFunctions.v1';

Future<String?> readRecentFunctions(String? customStoragePath) async {
  final value = _localStorage.callMethod<JSAny?>(
    'getItem'.toJS,
    _storageKey.toJS,
  );
  if (value == null) return null;
  return (value as JSString).toDart;
}

Future<void> writeRecentFunctions(
  String? customStoragePath,
  String contents,
) async {
  _localStorage.callMethod<JSAny?>(
    'setItem'.toJS,
    _storageKey.toJS,
    contents.toJS,
  );
}
