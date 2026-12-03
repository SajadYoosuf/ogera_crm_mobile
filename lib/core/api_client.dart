import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'constants.dart';
import 'net_log.dart';

class ApiClient {
  late final Dio _dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// Registered by AuthProvider after login/init; cleared on logout.
  /// Fires when any authenticated request receives a 401 so the user is
  /// automatically signed out instead of being stuck on error screens.
  static void Function()? onUnauthorized;

  ApiClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _dio.interceptors.add(NetLogInterceptor('app'));
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'access_token');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          // Only fire for authenticated requests so the login endpoint's 401
          // (wrong password) doesn't trigger an unwanted logout.
          if (error.response?.statusCode == 401 &&
              error.requestOptions.headers.containsKey('Authorization')) {
            ApiClient.onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  /// Shared client with the auth header. Used by the location queue uploader.
  Dio get dio => _dio;

  Future<Response> get(String path, {Map<String, dynamic>? params}) =>
      _dio.get(path, queryParameters: params);

  Future<Response> post(
    String path, {
    dynamic data,
    Duration? receiveTimeout,
  }) => _dio.post(
    path,
    data: data,
    options: receiveTimeout == null
        ? null
        : Options(receiveTimeout: receiveTimeout),
  );

  Future<void> saveToken(String token) =>
      _storage.write(key: 'access_token', value: token);

  Future<String?> getToken() => _storage.read(key: 'access_token');

  Future<void> clearToken() => _storage.delete(key: 'access_token');
}

final apiClient = ApiClient();
