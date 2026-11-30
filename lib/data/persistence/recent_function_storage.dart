import 'recent_function_storage_stub.dart'
    if (dart.library.html) 'recent_function_storage_web.dart'
    as impl;

Future<String?> readRecentFunctions(String? customStoragePath) =>
    impl.readRecentFunctions(customStoragePath);

Future<void> writeRecentFunctions(String? customStoragePath, String contents) =>
    impl.writeRecentFunctions(customStoragePath, contents);
