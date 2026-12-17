import 'dart:async';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Only application-owned strings may be displayed. Never interpolate an
/// exception, server message, URL, filename or diagnostic detail in a fallback.
abstract final class AppErrorHandler {
  static const offline =
      'Can’t connect to College Buddy. Check your internet connection.';
  static const timeout =
      'This is taking longer than expected. Please try again.';
  static const expired = 'Your session has expired. Please sign in again.';
  static const busy =
      'College Buddy is temporarily unavailable. Please try again later.';
  static const limited =
      'Too many requests. Please wait a moment before trying again.';
  static const recovery =
      'If this email is registered, check your inbox for a sign-in link.';
  static const tooLarge = 'Choose a file of 15 MB or less.';

  static String message(Object? error, String fallback,
      {String? duplicate, bool submission = false}) {
    if (error is UploadIssue) {
      return switch (error) {
        UploadIssue.pdfTooLarge => 'Choose a PDF of 5 MB or less.',
        UploadIssue.tooLarge => tooLarge,
        UploadIssue.unsupportedVideo => 'Choose a supported video file.',
        UploadIssue.unreadable =>
          'Could not read the selected file. Choose another file.',
      };
    }
    if (error is TimeoutException) return submission ? fallback : timeout;
    if (error is http.ClientException || error is AuthRetryableFetchException) {
      return submission ? fallback : offline;
    }
    if (error is PlatformException) {
      return switch (error.code) {
        'photo_access_denied' ||
        'camera_access_denied' ||
        'PERMISSION_DENIED' =>
          'Allow access in your device settings to continue.',
        _ => fallback,
      };
    }
    if (error is PostgrestException) {
      return switch (error.code) {
        '23505' => duplicate ?? 'This entry already exists.',
        '42501' => 'You don’t have permission to do this.',
        '23503' =>
          'This change conflicts with another record. Refresh and try again.',
        'PGRST301' ||
        'PGRST303' =>
          'We couldn’t verify your session. Please sign in again.',
        '57014' || 'PGRST003' => submission ? fallback : timeout,
        'PGRST000' || 'PGRST001' || 'PGRST002' => busy,
        _ => fallback,
      };
    }
    if (error is AuthException) {
      switch (error.code) {
        case 'session_expired':
        case 'session_not_found':
        case 'refresh_token_not_found':
          return expired;
        case 'weak_password':
          return 'Choose a stronger password and try again.';
        case 'same_password':
          return 'Choose a different password.';
        case 'over_email_send_rate_limit':
        case 'over_request_rate_limit':
          return limited;
      }
    }
    final status = switch (error) {
      AuthException e => e.statusCode,
      StorageException e => e.statusCode,
      _ => null,
    };
    return switch (status) {
      '403' when error is StorageException =>
        'Upload was blocked by storage rules. Check that PDFs are 5 MB or less.',
      '415' when error is StorageException =>
        'This file format is not supported.',
      '429' => limited,
      '413' => 'This file is too large. Choose a smaller file.',
      '500' || '502' || '503' || '504' => submission ? fallback : busy,
      _ => fallback,
    };
  }
}

enum UploadIssue implements Exception {
  tooLarge,
  pdfTooLarge,
  unsupportedVideo,
  unreadable
}
