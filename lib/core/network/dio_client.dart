import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';

/// Singleton Dio HTTP client with cookie jar for session management
class DioClient {
  DioClient._();

  static DioClient? _instance;
  static DioClient get instance => _instance ??= DioClient._();

  late final Dio _dio;
  late final CookieJar _cookieJar;

  bool _initialized = false;

  Dio get dio => _dio;
  CookieJar get cookieJar => _cookieJar;

  void initialize() {
    if (_initialized) return;

    _cookieJar = CookieJar();

    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        responseType: ResponseType.plain, // Always get raw string first
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    // Cookie management for session persistence
    _dio.interceptors.add(CookieManager(_cookieJar));

    // Minimal logging — only method + path, no headers/options noise
    // Response body is logged by the normalizer interceptor below

    // Response normalization — always parse JSON string into Map/List
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          debugPrint('[DIO] ${options.method} ${options.path}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          if (response.data is String) {
            final raw = (response.data as String).trim();
            if (raw.isNotEmpty) {
              try {
                response.data = jsonDecode(raw);
              } catch (_) {
                // Non-JSON response (e.g., HTML redirect) — leave as-is
              }
            }
          }
          handler.next(response);
        },
        onError: (error, handler) {
          // Normalize error messages
          if (error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.sendTimeout) {
            return handler.reject(
              DioException(
                requestOptions: error.requestOptions,
                error: 'Connection timed out. Please check your internet.',
                type: error.type,
              ),
            );
          }
          if (error.type == DioExceptionType.connectionError) {
            return handler.reject(
              DioException(
                requestOptions: error.requestOptions,
                error: 'No internet connection.',
                type: error.type,
              ),
            );
          }
          handler.next(error);
        },
      ),
    );

    _initialized = true;
  }

  /// Helper — ensures response.data is a Map<String, dynamic>.
  /// Handles String, Map, and List responses uniformly.
  static Map<String, dynamic>? parseResponseMap(dynamic data) {
    if (data == null) return null;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.isEmpty) return null;
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  /// Helper — extract a List from the 'data' key of a response map.
  static List<dynamic> extractDataList(Map<String, dynamic> map) {
    final d = map['data'];
    if (d is List) return d;
    return [];
  }

  /// Whether the response indicates success.
  /// Accepts: {state: "success"} OR just presence of 'data' key (many endpoints).
  static bool isSuccessResponse(Map<String, dynamic>? map) {
    if (map == null) return false;
    if (map['state'] == 'success') return true;
    if (map.containsKey('data')) return true;
    return false;
  }

  /// Send admin notification via REST endpoint.
  /// Fire-and-forget — errors are silently ignored.
  static Future<void> sendAdminNotification({
    required String title,
    required String body,
  }) async {
    try {
      await DioClient.instance._dio.post(
        ApiConstants.sendAdminNotification,
        data: {
          'title': title,
          'body': body,
        },
      );
    } catch (e) {
      debugPrint('[DIO] sendAdminNotification failed: $e');
    }
  }

  /// POST JSON request
  Future<Response> postJson(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    return _dio.post(path, data: data);
  }

  /// POST Multipart request
  Future<Response> postMultipart(
    String path, {
    required FormData formData,
  }) async {
    return _dio.post(
      path,
      data: formData,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(seconds: 120),
        receiveTimeout: const Duration(seconds: 120),
      ),
    );
  }

  /// GET request
  Future<Response> get(String path,
      {Map<String, dynamic>? queryParameters}) async {
    return _dio.get(path, queryParameters: queryParameters);
  }

  /// Clear all cookies (for logout)
  Future<void> clearCookies() async {
    await _cookieJar.deleteAll();
  }
}
