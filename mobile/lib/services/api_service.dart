import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';

class TokenStore {
  static const _access = 'uphaar_access';
  static const _refresh = 'uphaar_refresh';
  final _secure = const FlutterSecureStorage();

  static const _user = 'uphaar_cached_user';

  /// The last signed-in profile as JSON, for opening the app without waiting on the network.
  /// It lives in secure storage with the tokens. An older build kept it in plain preferences,
  /// so that copy is erased the first time this runs.
  Future<String?> readCachedUser() async {
    await _eraseLegacyUserCopy();
    return _secure.read(key: _user);
  }

  Future<void> saveCachedUser(String json) => _secure.write(key: _user, value: json);

  Future<void> clearCachedUser() async {
    await _secure.delete(key: _user);
    await _eraseLegacyUserCopy();
  }

  Future<void> _eraseLegacyUserCopy() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_user)) await prefs.remove(_user);
    } catch (_) {}
  }

  Future<String?> readAccess() => _read(_access);
  Future<String?> readRefresh() => _read(_refresh);

  Future<void> save(String access, String refresh) async {
    await _secure.write(key: _access, value: access);
    await _secure.write(key: _refresh, value: refresh);
    if (!kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_access);
    await prefs.remove(_refresh);
  }

  Future<void> clear() async {
    await _secure.delete(key: _access);
    await _secure.delete(key: _refresh);
    if (!kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_access);
    await prefs.remove(_refresh);
  }

  Future<String?> _read(String key) async {
    final current = await _secure.read(key: key);
    if (current != null || !kIsWeb) return current;
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(key);
    if (legacy == null || legacy.isEmpty) return null;
    await _secure.write(key: key, value: legacy);
    await prefs.remove(key);
    return legacy;
  }
}

class ApiService {
  Future<bool>? _refreshing;

  ApiService(this.tokens) {
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'content-type': 'application/json'},
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final access = await tokens.readAccess();
        if (access != null && access.isNotEmpty) {
          options.headers['authorization'] = 'Bearer $access';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        final response = error.response;
        final alreadyRetried = error.requestOptions.extra['retried'] == true;
        if (response?.statusCode == 401 && !alreadyRetried && !error.requestOptions.path.contains('/auth/')) {
          final refresh = await tokens.readRefresh();
          if (refresh != null && await _refreshOnce()) {
            final access = await tokens.readAccess();
            if (access != null && access.isNotEmpty) {
              final request = error.requestOptions;
              request.extra['retried'] = true;
              request.headers['authorization'] = 'Bearer $access';
              final replay = await dio.fetch(request);
              return handler.resolve(replay);
            }
          } else if (refresh != null && await tokens.readRefresh() == refresh) {
            await tokens.clear();
            clearCachedMedia();
          }
        }
        handler.next(error);
      },
    ));
  }

  final TokenStore tokens;
  late final Dio dio;
  final Map<String, Uint8List> _imageCache = {};

  void clearCachedMedia([String pathPrefix = '']) {
    _imageCache.removeWhere((key, _) => key.startsWith(pathPrefix));
  }

  Future<Uint8List?> fetchProtectedBytes(String path) async {
    final cached = _imageCache[path];
    if (cached != null) return cached;
    try {
      final response = await dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = response.data;
      if (data == null || data.isEmpty) return null;
      final bytes = Uint8List.fromList(data);
      if (_imageCache.length > 60) {
        _imageCache.remove(_imageCache.keys.first);
      }
      _imageCache[path] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _refreshOnce() {
    final existing = _refreshing;
    if (existing != null) return existing;
    final run = _refresh();
    _refreshing = run;
    return run.whenComplete(() {
      if (identical(_refreshing, run)) _refreshing = null;
    });
  }

  Future<bool> _refresh() async {
    final refresh = await tokens.readRefresh();
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final refreshed = await Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl)).post(
        '/api/auth/refresh',
        data: {'refreshToken': refresh},
      );
      final access = refreshed.data['accessToken'] as String;
      final nextRefresh = refreshed.data['refreshToken'] as String;
      await tokens.save(access, nextRefresh);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    final response = await dio.get(path);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body) async {
    final response = await dio.post(path, data: body);
    if (response.data is Map) return Map<String, dynamic>.from(response.data as Map);
    return {};
  }

  String messageOf(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['error'] is String) return data['error'] as String;
      return 'Could not reach Uphaar.';
    }
    if (error is Exception) {
      const prefix = 'Exception: ';
      final text = error.toString();
      if (text.startsWith(prefix) && text.length > prefix.length) return text.substring(prefix.length);
    }
    return 'Something went wrong.';
  }
}
