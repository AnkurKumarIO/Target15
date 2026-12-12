// Dev mode has been permanently disabled for production.
// devModeProvider always returns false so all dev branches are dead code.
// The file is kept to avoid touching every provider that imports it.
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Always false in production — dev bypass is disabled.
final devModeProvider = Provider<bool>((ref) => false);
