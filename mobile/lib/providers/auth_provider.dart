import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../services/google_sign_in_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this.api);

  final ApiService api;
  Map<String, dynamic>? user;
  bool ready = false;
  String? bootError;

  bool get signedIn => user != null;

  static const _userCacheKey = 'uphaar_cached_user';

  /// Opens the app without waiting on the network. With a saved session the
  /// last known profile is used straight away and refreshed behind the scenes.
  Future<void> boot() async {
    try {
      final access = await api.tokens.readAccess();
      if (access == null) return;
      final cached = await _readCachedUser();
      if (cached != null) {
        user = cached;
        unawaited(_revalidate());
        return;
      }
      await _revalidate().timeout(
        const Duration(seconds: 4),
        onTimeout: () => bootError = 'Could not reach Uphaar.',
      );
    } finally {
      ready = true;
      notifyListeners();
    }
  }

  Future<void> _revalidate() async {
    try {
      final me = await api.getJson('/api/users/me');
      user = Map<String, dynamic>.from(me['user'] as Map);
      bootError = null;
      unawaited(_cacheUser());
    } catch (error) {
      final statusCode = error is DioException
          ? error.response?.statusCode
          : null;
      if (statusCode == null || statusCode == 429 || statusCode >= 500) {
        // Offline or the server is busy: keep whoever was signed in.
        if (user == null) bootError = api.messageOf(error);
      } else {
        await api.tokens.clear();
        api.clearCachedMedia();
        await _cacheUser();
        user = null;
      }
    }
    if (ready) notifyListeners();
  }

  Future<Map<String, dynamic>?> _readCachedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_userCacheKey);
      if (raw == null) return null;
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (user == null) {
        await prefs.remove(_userCacheKey);
      } else {
        await prefs.setString(_userCacheKey, jsonEncode(user));
      }
    } catch (_) {}
  }

  Future<void> login(String email, String password) async {
    final data = await api.postJson('/api/auth/login', {
      'email': email,
      'password': password,
    });
    await _keep(data);
  }

  Future<void> signup(String name, String email, String password) async {
    final data = await api.postJson('/api/auth/signup', {
      'displayName': name,
      'email': email,
      'password': password,
    });
    await _keep(data);
  }

  /// Returns false when the person closes the Google account picker.
  Future<bool> signInWithGoogle() async {
    final result = await GoogleSignInService().signInWithAccountPicker();
    if (result is GoogleSignInNativeCancelled) return false;
    if (result is! GoogleSignInNativeSuccess) {
      final message = result is GoogleSignInNativeFailure
          ? result.message
          : 'Google sign-in failed.';
      throw Exception(message);
    }
    final data = await api.postJson('/api/auth/google', {
      'idToken': result.idToken,
    });
    await _keep(data);
    return true;
  }

  Future<void> completeAccount({
    required String displayName,
    required String handle,
    required String password,
  }) async {
    final data = await api.postJson('/api/auth/complete-account', {
      'displayName': displayName,
      'handle': handle,
      'password': password,
    });
    await _keep(data);
  }

  Future<void> linkGoogle() async {
    final result = await GoogleSignInService().signInWithAccountPicker();
    if (result is GoogleSignInNativeCancelled) return;
    if (result is! GoogleSignInNativeSuccess) {
      final message = result is GoogleSignInNativeFailure
          ? result.message
          : 'Google sign-in failed.';
      throw Exception(message);
    }
    await api.postJson('/api/auth/link-google', {'idToken': result.idToken});
    user = {...?user, 'googleLinked': true};
    notifyListeners();
  }

  Future<void> unlinkGoogle() async {
    await api.postJson('/api/auth/unlink-google', {});
    user = {...?user, 'googleLinked': false};
    notifyListeners();
  }

  Future<void> logout() async {
    final refresh = await api.tokens.readRefresh();
    // Sign out on screen first. Revoking the token on the server can finish later.
    await api.tokens.clear();
    api.clearCachedMedia();
    user = null;
    bootError = null;
    notifyListeners();
    await _cacheUser();
    if (refresh != null && refresh.isNotEmpty) {
      unawaited(
        api.dio
            .post('/api/auth/logout', data: {'refreshToken': refresh})
            .then<void>((_) {}, onError: (_) {}),
      );
    }
  }

  Future<void> _keep(Map<String, dynamic> data) async {
    api.clearCachedMedia();
    await api.tokens.save(
      data['accessToken'] as String,
      data['refreshToken'] as String,
    );
    user = Map<String, dynamic>.from(data['user'] as Map);
    bootError = null;
    notifyListeners();
    unawaited(_cacheUser());
  }

  void clearBootError() {
    bootError = null;
    notifyListeners();
  }

  void applyUser(Map<String, dynamic> updated) {
    user = {...?user, ...updated};
    notifyListeners();
    unawaited(_cacheUser());
  }
}
