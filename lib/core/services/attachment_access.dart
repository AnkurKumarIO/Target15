import 'package:supabase_flutter/supabase_flutter.dart';
import '../env/app_env.dart';

/// Stored URLs are stable object identifiers. Never persist a signed URL.
abstract final class AttachmentAccess {
  static const prefix = '/storage/v1/object/public/attachments/';

  static String? objectPath(String url, String project) {
    final uri = Uri.tryParse(url);
    final base = Uri.tryParse(project);
    if (uri == null ||
        base == null ||
        !uri.hasAuthority ||
        !base.hasAuthority ||
        uri.scheme != base.scheme ||
        uri.host != base.host ||
        uri.port != base.port ||
        uri.userInfo.isNotEmpty ||
        !uri.path.startsWith(prefix)) {
      return null;
    }
    final path = uri.path.substring(prefix.length);
    if (!RegExp(r'^[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+$')
            .hasMatch(path) ||
        path.endsWith('/..') ||
        path.endsWith('/.')) {
      throw const FormatException('Invalid attachment path');
    }
    return path;
  }

  static Future<String> resolve(String url) async {
    final path = objectPath(url, AppEnv.supabaseUrl);
    if (path == null) return url;
    return Supabase.instance.client.storage
        .from('attachments')
        .createSignedUrl(path, 120);
  }
}
