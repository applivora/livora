import 'package:cloud_functions/cloud_functions.dart';

/// Runs one of the actions listed in functions/index.js. They share a single
/// Cloud Function, which starts faster and stays within Google's free limits.
Future<HttpsCallableResult<T>> callServer<T>(
  String name, [
  Map<String, dynamic>? data,
  Duration timeout = const Duration(seconds: 60),
]) => FirebaseFunctions.instance
    .httpsCallable('api', options: HttpsCallableOptions(timeout: timeout))
    .call<T>({'name': name, 'data': data ?? const <String, dynamic>{}});
