import 'dart:convert';

import 'package:homl/helpers/local_storage_manager.dart';

/// The account signed in on this device, read from the `user_id` claim of
/// the stored refresh token (no signature check: this only keeps one
/// account's data away from the next one). Null without a readable token.
Future<String?> signedInAccountId() async {
  final token =
      await LocalStorageManager.getValue(LocalStorageKey.refreshToken);
  final parts = token?.split('.');
  if (parts == null || parts.length != 3) return null;
  try {
    final claims =
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))))
            as Map<String, dynamic>;
    final userId = claims['user_id'];
    return userId == null ? null : '$userId';
  } catch (_) {
    return null;
  }
}
