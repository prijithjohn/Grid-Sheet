import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('window')
external JSObject get _window;

Future<String?> saveFileOnWeb({
  required Uint8List bytes,
  required String suggestedName,
  required String mimeType,
}) async {
  try {
    if (_window.has('showSaveFilePicker')) {
      final options = JSObject();
      options['suggestedName'] = suggestedName.toJS;

      final promise = _window.callMethod<JSPromise<JSObject>>(
        'showSaveFilePicker'.toJS,
        options,
      );
      final fileHandle = await promise.toDart;
      final writablePromise = fileHandle.callMethod<JSPromise<JSObject>>(
        'createWritable'.toJS,
      );
      final writable = await writablePromise.toDart;

      final writePromise = writable.callMethod<JSPromise<JSAny?>>(
        'write'.toJS,
        bytes.toJS,
      );
      await writePromise.toDart;

      final closePromise = writable.callMethod<JSPromise<JSAny?>>('close'.toJS);
      await closePromise.toDart;

      final nameProperty = fileHandle['name'];
      if (nameProperty != null) {
        return (nameProperty as JSString).toDart;
      }
      return suggestedName;
    }
  } catch (_) {
    // Fall back to standard Blob download if showSaveFilePicker throws,
    // is unsupported, or runs in headless / automated environments.
  }

  try {
    _fallbackBlobDownload(bytes, suggestedName, mimeType);
    return suggestedName;
  } catch (_) {
    return null;
  }
}

void _fallbackBlobDownload(Uint8List bytes, String fileName, String mimeType) {
  final doc = _window['document'] as JSObject;
  final urlObj = _window['URL'] as JSObject;
  final blobCtor = _window['Blob'] as JSFunction;

  final blobParts = JSArray();
  blobParts.add(bytes.toJS);

  final blobOptions = JSObject();
  blobOptions['type'] = mimeType.toJS;

  final blob = blobCtor.callAsConstructor<JSObject>(blobParts, blobOptions);
  final blobUrl = urlObj.callMethod<JSString>('createObjectURL'.toJS, blob);

  final anchor = doc.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
  anchor['href'] = blobUrl;
  anchor['download'] = fileName.toJS;
  anchor['style'] = JSObject();
  (anchor['style'] as JSObject)['display'] = 'none'.toJS;

  final body = doc['body'] as JSObject;
  body.callMethod('appendChild'.toJS, anchor);
  anchor.callMethod('click'.toJS);
  body.callMethod('removeChild'.toJS, anchor);

  // Delay revoking blob URL so the browser download manager has time to process it
  Future.delayed(const Duration(seconds: 3), () {
    try {
      urlObj.callMethod('revokeObjectURL'.toJS, blobUrl);
    } catch (_) {}
  });
}
