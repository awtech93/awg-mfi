import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';

/// Self-hosted REST API client for the AWG-MFI on-premise backend.
/// Stores short-lived JWT access tokens in hardware-backed secure storage.
class MfiApiClient {
  static const String _kAccessTokenKey = 'mfi_access_token';
  static const String _kRefreshTokenKey = 'mfi_refresh_token';

  final Dio _dio;
  final FlutterSecureStorage _storage;
  String? _memoryToken;

  MfiApiClient({Dio? dio, FlutterSecureStorage? storage})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: MfiApiConfig.baseUrl,
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
                headers: {'Content-Type': 'application/json'},
              ),
            ),
        _storage = storage ?? const FlutterSecureStorage() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = _memoryToken ?? await _storage.read(key: _kAccessTokenKey);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  Future<bool> hasToken() async {
    final token = _memoryToken ?? await _storage.read(key: _kAccessTokenKey);
    return token != null && token.isNotEmpty;
  }

  Future<void> saveTokens({required String accessToken, String? refreshToken}) async {
    _memoryToken = accessToken;
    await _storage.write(key: _kAccessTokenKey, value: accessToken);
    if (refreshToken != null) {
      await _storage.write(key: _kRefreshTokenKey, value: refreshToken);
    }
  }

  Future<void> clearTokens() async {
    _memoryToken = null;
    await _storage.delete(key: _kAccessTokenKey);
    await _storage.delete(key: _kRefreshTokenKey);
  }

  Future<Response<dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _dio.get(path, queryParameters: query);

  Future<Response<dynamic>> post(String path, {Object? data}) =>
      _dio.post(path, data: data);

  Future<Response<dynamic>> patch(String path, {Object? data}) =>
      _dio.patch(path, data: data);

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final res = await post('/auth/login', data: {'email': email, 'password': password});
    final map = Map<String, dynamic>.from(res.data as Map);
    await saveTokens(
      accessToken: map['accessToken']?.toString() ?? '',
      refreshToken: map['refreshToken']?.toString(),
    );
    return map;
  }

  Future<Map<String, dynamic>> signup({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String homeBranchId,
  }) async {
    final res = await post('/auth/signup', data: {
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'password': password,
      'homeBranchId': homeBranchId,
    });
    final map = Map<String, dynamic>.from(res.data as Map);
    await saveTokens(
      accessToken: map['accessToken']?.toString() ?? '',
      refreshToken: map['refreshToken']?.toString(),
    );
    return map;
  }
}
