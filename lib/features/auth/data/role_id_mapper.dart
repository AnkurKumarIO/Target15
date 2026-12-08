/// Maps official role-holder login IDs to their Supabase Auth email addresses.
abstract final class RoleIdMapper {
  /// Email domain reserved for official role-holder accounts.
  static const String roleDomain = 'roles.collegebuddy.vnit';

  static final RegExp _validIdPattern = RegExp(r'^[a-z0-9_-]+$');

  /// Validates a raw role ID entered by the user.
  /// Returns `null` if valid, or a user-facing validation message otherwise.
  static String? validate(String? rawId) {
    final trimmed = rawId?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'ID is required';
    }
    if (!_validIdPattern.hasMatch(trimmed.toLowerCase())) {
      return 'ID can only contain letters, digits, hyphens (-), and underscores (_)';
    }
    return null;
  }

  /// Normalizes [rawId] (trim + lowercase) and maps it to `<id>@roles.collegebuddy.vnit`.
  /// Throws a [FormatException] if [rawId] is empty or contains invalid characters.
  static String toEmail(String rawId) {
    final error = validate(rawId);
    if (error != null) {
      throw FormatException(error);
    }
    final normalized = rawId.trim().toLowerCase();
    return '$normalized@$roleDomain';
  }
}
