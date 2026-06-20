import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers.dart';
import 'sync_service.dart';

final authUserProvider = StreamProvider<User?>((ref) async* {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) {
    yield null;
    return;
  }

  yield client.auth.currentUser;
  await for (final event in client.auth.onAuthStateChange) {
    yield event.session?.user;
  }
});

final authControllerProvider = Provider<AuthController>((ref) {
  return AuthController(
    ref.watch(supabaseClientProvider),
    ref.watch(syncServiceProvider),
  );
});

class AuthController {
  const AuthController(this._client, this._sync);

  final SupabaseClient? _client;
  final SyncService _sync;

  bool get isConfigured => _client != null;

  /// Sign in with an existing email + password account, then pull/push data.
  Future<void> signInWithEmail(String email, String password) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await _sync.syncAll();
    } on AuthException catch (error) {
      throw AuthActionException(_friendly(error));
    }
  }

  /// Register a new email + password account.
  ///
  /// Returns `true` when Supabase requires email confirmation (no active
  /// session yet) so the UI can tell the user to check their inbox.
  Future<bool> signUpWithEmail(String email, String password) async {
    final client = _client;
    if (client == null) return false;
    try {
      final res = await client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      if (res.session != null) {
        await _sync.syncAll();
        return false;
      }
      return true;
    } on AuthException catch (error) {
      throw AuthActionException(_friendly(error));
    }
  }

  /// Anonymous "try it now" session — data is tied to a throwaway user.
  Future<void> signInFast() async {
    final client = _client;
    if (client == null) return;
    try {
      await client.auth.signInAnonymously();
      await _sync.syncAll();
    } on AuthException catch (error) {
      throw AuthActionException(_friendly(error));
    }
  }

  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    await client.auth.signOut();
  }

  Future<void> syncNow() => _sync.syncAll();

  /// Maps raw Supabase auth errors to friendly Vietnamese messages.
  String _friendly(AuthException error) {
    final message = error.message;
    if (message.contains('Invalid login credentials')) {
      return 'Email hoặc mật khẩu không đúng.';
    }
    if (message.contains('Email not confirmed')) {
      return 'Email chưa được xác nhận. Kiểm tra hộp thư trước.';
    }
    if (message.contains('already registered') ||
        message.contains('User already registered')) {
      return 'Email này đã được đăng ký. Hãy đăng nhập.';
    }
    if (message.contains('Password should be at least')) {
      return 'Mật khẩu quá ngắn (tối thiểu 6 ký tự).';
    }
    if (message.contains('Unable to validate email address')) {
      return 'Email không hợp lệ.';
    }
    if (message.contains('Anonymous sign-ins are disabled') ||
        message.contains('anonymous_provider_disabled')) {
      return 'Bật Anonymous sign-ins trong Supabase Auth trước.';
    }
    return message;
  }
}

class AuthActionException implements Exception {
  const AuthActionException(this.message);

  final String message;

  @override
  String toString() => message;
}
