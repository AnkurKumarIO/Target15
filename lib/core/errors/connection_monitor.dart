import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Observe transport failures only. A server response, including a rejected
/// request, means the connection is working. Never replay a failed write.
class ConnectionMonitor extends http.BaseClient {
  ConnectionMonitor(this._client, this._origin);
  final http.Client _client;
  final Uri _origin;
  final disconnected = ValueNotifier(false);
  Timer? _timer;
  bool _closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.origin != _origin.origin) return _client.send(request);
    try {
      final response = await _client.send(request);
      _connected();
      return response;
    } on http.ClientException {
      if (!_closed && !disconnected.value) {
        disconnected.value = true;
        _scheduleCheck();
      }
      rethrow;
    }
  }

  void _connected() {
    if (_closed) return;
    _timer?.cancel();
    disconnected.value = false;
  }

  void _scheduleCheck() {
    _timer = Timer(const Duration(seconds: 15), () async {
      try {
        // Check only the project origin, without credentials or request data.
        await _client
            .head(Uri.parse(_origin.origin))
            .timeout(const Duration(seconds: 6));
        _connected();
      } catch (_) {
        if (!_closed && disconnected.value) _scheduleCheck();
      }
    });
  }

  @override
  void close() {
    _closed = true;
    _timer?.cancel();
    disconnected.dispose();
    _client.close();
  }
}
