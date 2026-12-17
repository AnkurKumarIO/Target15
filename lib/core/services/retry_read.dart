import 'dart:async';
import 'dart:math';
import 'package:http/http.dart' as http;

/// Idempotent reads only. Do not retry permission, validation or auth errors.
Future<T> retryRead<T>(Future<T> Function() read,
    {Duration base = const Duration(milliseconds: 400)}) async {
  for (var attempt = 0;; attempt++) {
    try {
      return await read();
    } catch (error) {
      if (attempt >= 2 ||
          (error is! TimeoutException && error is! http.ClientException)) {
        rethrow;
      }
      await Future<void>.delayed(base * (1 << attempt) +
          Duration(milliseconds: Random().nextInt(base.inMilliseconds + 1)));
    }
  }
}
