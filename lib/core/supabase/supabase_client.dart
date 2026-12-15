import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../errors/connection_monitor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/auth/data/dev_auth_provider.dart';
import '../env/app_env.dart';

/// Central Supabase client instance provider
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Current authenticated Supabase User (stream)
final authStateChangesProvider = StreamProvider<AuthState>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client.auth.onAuthStateChange;
});

/// Current authenticated user (sync)
final currentUserProvider = Provider<User?>((ref) {
  if (ref.watch(devModeProvider)) {
    return devUser;
  }
  ref.watch(authStateChangesProvider);
  final client = ref.watch(supabaseClientProvider);
  return client.auth.currentUser;
});

bool get handlesMobileAuthLinks =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

const mobileAuthCallback = 'collegebuddy://login-callback/';

/// Initialize Supabase Flutter SDK
Future<ValueListenable<bool>> initSupabase() async {
  final url = AppEnv.supabaseUrl.trim();
  final anonKey = AppEnv.supabaseAnonKey.trim();
  if (url.isEmpty || anonKey.isEmpty) {
    throw StateError(
      'Supabase is not configured. Set SUPABASE_URL and SUPABASE_ANON_KEY '
      'in .env or provide both with --dart-define.',
    );
  }

  final uri = Uri.tryParse(url);
  if (uri == null ||
      !uri.hasAuthority ||
      !{'http', 'https'}.contains(uri.scheme) ||
      uri.host.split('.').first.toLowerCase().startsWith('your-') ||
      uri.host.toLowerCase().contains('example')) {
    throw StateError(
      'SUPABASE_URL must be the URL of your Supabase project.',
    );
  }
  if (anonKey.toLowerCase().startsWith('your-') ||
      anonKey.toLowerCase().contains('placeholder')) {
    throw StateError(
      'SUPABASE_ANON_KEY must be the public key for your Supabase project.',
    );
  }

  final connectionMonitor = ConnectionMonitor(http.Client(), uri);
  await Supabase.initialize(
    url: url,
    publishableKey: anonKey,
    httpClient: connectionMonitor,
    authOptions: FlutterAuthClientOptions(
      // MobileAuthLinks owns the one-time exchange and shows failures.
      detectSessionInUri: !handlesMobileAuthLinks,
      authFlowType: AuthFlowType.pkce,
    ),
  );
  return connectionMonitor.disconnected;
}
