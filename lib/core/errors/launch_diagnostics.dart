import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Best-effort aggregate counters. Never transmit exception values or stacks.
void installLaunchDiagnostics() {
  if (!kReleaseMode) return;
  final last = <String, DateTime>{};
  Future<void> report(String category) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      final now = DateTime.now();
      if (last[category] != null &&
          now.difference(last[category]!) < const Duration(minutes: 1)) {
        return;
      }
      last[category] = now;
      await client
          .rpc<void>('report_app_error', params: {'category_name': category});
    } catch (_) {
      // A reporting outage must never trigger recursive error handling.
    }
  }

  final framework = FlutterError.onError;
  FlutterError.onError = (details) {
    unawaited(report('framework'));
    framework?.call(details);
  };
  final runtime = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(report('runtime'));
    return runtime?.call(error, stack) ?? false;
  };
}
