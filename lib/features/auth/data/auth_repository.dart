import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';

import '../../../core/utils/extensions.dart';

/// Simple value object for an educational system option returned by
/// `/mobile_get_educational_systems`.
class EducationalSystem {
  final int eduId;
  final String name;

  const EducationalSystem({required this.eduId, required this.name});

  factory EducationalSystem.fromJson(Map<String, dynamic> json) {
    final id = json['edu_id'];
    return EducationalSystem(
      eduId: id is num ? id.toInt() : int.tryParse(id?.toString() ?? '') ?? 0,
      name: json['educational_system']?.toString() ?? '',
    );
  }
}

/// Repository for all authentication API calls
class AuthRepository {
  final DioClient _client;

  AuthRepository(this._client);

  /// API 1: Login
  Future<ApiResponse<Map<String, dynamic>>> login({
    required String mobile,
    required String password,
    required String accountType,
  }) async {
    debugPrint('═══════════════════════════════════════════');
    debugPrint('[AuthRepo] LOGIN REQUEST');
    debugPrint('[AuthRepo] mobile: $mobile');
    debugPrint('[AuthRepo] password: $password');
    debugPrint('[AuthRepo] accountType: $accountType');
    debugPrint('═══════════════════════════════════════════');
    try {
      final response = await _client.postJson(
        ApiConstants.login,
        data: {
          'mobile': mobile,
          'password': password,
          'account_type': accountType,
        },
      );
      debugPrint('[AuthRepo] LOGIN RAW RESPONSE statusCode: ${response.statusCode}');
      debugPrint('[AuthRepo] LOGIN RAW RESPONSE type: ${response.data.runtimeType}');
      debugPrint('[AuthRepo] LOGIN RAW RESPONSE data: ${response.data}');
      final map = DioClient.parseResponseMap(response.data);
      debugPrint('[AuthRepo] LOGIN PARSED MAP: $map');
      if (map == null) {
        debugPrint('[AuthRepo] LOGIN → FAILURE: map is null');
        return ApiResponse.failure(message: 'Invalid response');
      }
      final result = ApiResponse.fromJson(
        map,
        fromData: (data) => data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
      debugPrint('[AuthRepo] LOGIN RESULT → success: ${result.success}, state: ${result.state}, message: ${result.message}');
      debugPrint('[AuthRepo] LOGIN RESULT → data: ${result.data}');
      debugPrint('═══════════════════════════════════════════');
      return result;
    } catch (e) {
      debugPrint('[AuthRepo] LOGIN ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 2: Change password
  Future<ApiResponse> changePassword({
    required String mobile,
    required String password,
  }) async {
    try {
      final response = await _client.postJson(
        ApiConstants.changePassword,
        data: {'mobile': mobile.normalizedMobile, 'password': password},
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return ApiResponse.fromJson(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 3: Logout
  /// Server returns an HTML redirect, not JSON — treat any completed request as success.
  Future<ApiResponse> logout() async {
    try {
      await _client.dio.post(
        ApiConstants.logout,
        options: Options(
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      // Clear cookies so the session is fully terminated
      await _client.clearCookies();
      return ApiResponse.success();
    } catch (e) {
      // Even on error, clear cookies to ensure clean state
      await _client.clearCookies();
      return ApiResponse.success();
    }
  }

  /// API 4: Create parent account
  Future<ApiResponse<Map<String, dynamic>>> createParentAccount({
    required String parentMobileCreate,
    required String parentPasswordCreate,
  }) async {
    debugPrint('═══════════════════════════════════════════');
    debugPrint('[AuthRepo] CREATE PARENT ACCOUNT REQUEST');
    debugPrint('[AuthRepo] parentMobileCreate: $parentMobileCreate');
    debugPrint('[AuthRepo] parentPasswordCreate: $parentPasswordCreate');
    debugPrint('═══════════════════════════════════════════');
    try {
      final response = await _client.postJson(
        ApiConstants.createParentAccount,
        data: {
          'parent_mobile_create': parentMobileCreate,
          'parent_password_create': parentPasswordCreate,
        },
      );
      debugPrint('[AuthRepo] CREATE PARENT RAW RESPONSE statusCode: ${response.statusCode}');
      debugPrint('[AuthRepo] CREATE PARENT RAW RESPONSE data: ${response.data}');
      final map = DioClient.parseResponseMap(response.data);
      debugPrint('[AuthRepo] CREATE PARENT PARSED MAP: $map');
      if (map == null) {
        debugPrint('[AuthRepo] CREATE PARENT → FAILURE: map is null');
        return ApiResponse.failure(message: 'Invalid response');
      }
      final result = ApiResponse.fromJson(
        map,
        fromData: (data) => data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
      debugPrint('[AuthRepo] CREATE PARENT RESULT → success: ${result.success}, state: ${result.state}');
      debugPrint('═══════════════════════════════════════════');
      return result;
    } catch (e) {
      debugPrint('[AuthRepo] CREATE PARENT ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 5: Create student account
  Future<ApiResponse<Map<String, dynamic>>> createStudentAccount({
    required String studentName,
    required String studentMobile,
    required String parentMobile,
    required String studentEmail,
    required String schoolName,
    required String schoolYear,
    required String educationalSystem,
    required String password,
  }) async {
    debugPrint('═══════════════════════════════════════════');
    debugPrint('[AuthRepo] CREATE STUDENT REQUEST');
    debugPrint('[AuthRepo] studentName: $studentName');
    debugPrint('[AuthRepo] studentMobile: $studentMobile');
    debugPrint('[AuthRepo] parentMobile: $parentMobile');
    debugPrint('[AuthRepo] studentEmail: $studentEmail');
    debugPrint('[AuthRepo] schoolName: $schoolName');
    debugPrint('[AuthRepo] schoolYear: $schoolYear');
    debugPrint('[AuthRepo] educationalSystem: $educationalSystem');
    debugPrint('[AuthRepo] password: $password');
    debugPrint('[AuthRepo] code: 51');
    debugPrint('═══════════════════════════════════════════');
    try {
      final response = await _client.postJson(
        ApiConstants.createStudent,
        data: {
          'student_name': studentName,
          'student_mobile': studentMobile,
          'parent_mobile': parentMobile,
          'student_email': studentEmail,
          'school_name': schoolName,
          'school_year': schoolYear,
          'educational_system': educationalSystem,
          'password': password,
          'code': '51',
        },
      );
      debugPrint('[AuthRepo] CREATE STUDENT RAW RESPONSE statusCode: ${response.statusCode}');
      debugPrint('[AuthRepo] CREATE STUDENT RAW RESPONSE type: ${response.data.runtimeType}');
      debugPrint('[AuthRepo] CREATE STUDENT RAW RESPONSE data: ${response.data}');
      final map = DioClient.parseResponseMap(response.data);
      debugPrint('[AuthRepo] CREATE STUDENT PARSED MAP: $map');
      if (map == null) {
        debugPrint('[AuthRepo] CREATE STUDENT → FAILURE: map is null');
        return ApiResponse.failure(message: 'Invalid response');
      }
      // Return full map so caller can read state + student_id
      final state = map['state']?.toString() ?? '';
      debugPrint('[AuthRepo] CREATE STUDENT → state: "$state"');
      if (state == 'success') {
        debugPrint('[AuthRepo] CREATE STUDENT → SUCCESS, student_id: ${map['student_id']}');
        return ApiResponse.success(data: map);
      }
      debugPrint('[AuthRepo] CREATE STUDENT → FAILURE state: "$state"');
      return ApiResponse(
        success: false,
        state: state,
        message: state,
        data: map,
      );
    } catch (e) {
      debugPrint('[AuthRepo] CREATE STUDENT ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 5: Confirm WhatsApp code
  Future<ApiResponse<Map<String, dynamic>>> confirmWaCode({
    required String mobile,
    required String waCode,
    required String accountType,
  }) async {
    debugPrint('═══════════════════════════════════════════');
    debugPrint('[AuthRepo] CONFIRM WA CODE REQUEST');
    debugPrint('[AuthRepo] mobile: $mobile');
    debugPrint('[AuthRepo] waCode: $waCode');
    debugPrint('[AuthRepo] accountType: $accountType');
    debugPrint('═══════════════════════════════════════════');
    try {
      final response = await _client.postJson(
        ApiConstants.confirmWaCode,
        data: {
          'mobile': mobile,
          'wa_code': waCode,
          'account_type': accountType,
        },
      );
      debugPrint('[AuthRepo] CONFIRM WA CODE RAW RESPONSE statusCode: ${response.statusCode}');
      debugPrint('[AuthRepo] CONFIRM WA CODE RAW RESPONSE data: ${response.data}');
      final map = DioClient.parseResponseMap(response.data);
      debugPrint('[AuthRepo] CONFIRM WA CODE PARSED MAP: $map');
      if (map == null) {
        debugPrint('[AuthRepo] CONFIRM WA CODE → FAILURE: map is null');
        return ApiResponse.failure(message: 'Invalid response');
      }
      final result = ApiResponse.fromJson(
        map,
        fromData: (data) => data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
      debugPrint('[AuthRepo] CONFIRM WA CODE RESULT → success: ${result.success}, state: ${result.state}');
      debugPrint('═══════════════════════════════════════════');
      return result;
    } catch (e) {
      debugPrint('[AuthRepo] CONFIRM WA CODE ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 6: Expire WhatsApp code
  Future<ApiResponse> waCodeExpire({required String mobile}) async {
    debugPrint('[AuthRepo] WA CODE EXPIRE REQUEST → mobile: $mobile');
    try {
      final response = await _client.postJson(
        ApiConstants.waCodeExpire,
        data: {'mobile': mobile},
      );
      debugPrint('[AuthRepo] WA CODE EXPIRE RAW RESPONSE: ${response.data}');
      final map = DioClient.parseResponseMap(response.data);
      debugPrint('[AuthRepo] WA CODE EXPIRE PARSED MAP: $map');
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      final result = ApiResponse.fromJson(map);
      debugPrint('[AuthRepo] WA CODE EXPIRE RESULT → success: ${result.success}, state: ${result.state}');
      return result;
    } catch (e) {
      debugPrint('[AuthRepo] WA CODE EXPIRE ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 7: Send WhatsApp code.
  ///
  /// [email] is optional. When provided, the backend will use it as the
  /// email fallback if the WhatsApp send fails (otherwise the backend
  /// looks up student_email by mobile). The response now includes a
  /// `delivery_method` field ("whatsapp" or "email") which the caller
  /// can read from `result.data['delivery_method']` to inform the user
  /// where the OTP was actually sent.
  Future<ApiResponse<Map<String, dynamic>>> sendWaCode({
    required String mobile,
    required String accountType,
    String? email,
  }) async {
    debugPrint('═══════════════════════════════════════════');
    debugPrint('[AuthRepo] SEND WA CODE REQUEST');
    debugPrint('[AuthRepo] mobile: $mobile');
    debugPrint('[AuthRepo] accountType: $accountType');
    debugPrint('[AuthRepo] email: ${email ?? '<none>'}');
    debugPrint('═══════════════════════════════════════════');
    try {
      final body = <String, dynamic>{
        'mobile': mobile,
        'account_type': accountType,
      };
      if (email != null && email.trim().isNotEmpty) {
        body['email'] = email.trim();
      }
      final response = await _client.postJson(
        ApiConstants.sendWaCode,
        data: body,
      );
      debugPrint('[AuthRepo] SEND WA CODE RAW RESPONSE statusCode: ${response.statusCode}');
      debugPrint('[AuthRepo] SEND WA CODE RAW RESPONSE data: ${response.data}');
      final map = DioClient.parseResponseMap(response.data);
      debugPrint('[AuthRepo] SEND WA CODE PARSED MAP: $map');
      if (map == null) {
        debugPrint('[AuthRepo] SEND WA CODE → FAILURE: map is null');
        return ApiResponse.failure(message: 'Invalid response');
      }
      final result = ApiResponse.fromJson(
        map,
        fromData: (data) => data is Map
            ? Map<String, dynamic>.from(data)
            : <String, dynamic>{},
      );
      debugPrint('[AuthRepo] SEND WA CODE RESULT → success: ${result.success}, state: ${result.state}, delivery_method: ${result.data?['delivery_method']}');
      debugPrint('═══════════════════════════════════════════');
      return result;
    } catch (e) {
      debugPrint('[AuthRepo] SEND WA CODE ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Fetch the list of educational systems for the sign-up dropdown.
  /// Returns an empty list on failure so the caller can fall back to a
  /// hard-coded default if desired.
  Future<ApiResponse<List<EducationalSystem>>> getEducationalSystems() async {
    try {
      final response = await _client.postJson(
        ApiConstants.getEducationalSystems,
        data: const <String, dynamic>{},
      );
      debugPrint('[AuthRepo] GET EDU SYSTEMS RAW: ${response.data}');
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      final state = map['state']?.toString() ?? '';
      if (state != 'success') {
        return ApiResponse(
          success: false,
          state: state,
          message: map['reason']?.toString() ?? state,
          data: const <EducationalSystem>[],
        );
      }
      final raw = map['data'];
      final list = <EducationalSystem>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            list.add(EducationalSystem.fromJson(
              Map<String, dynamic>.from(item),
            ));
          }
        }
      }
      return ApiResponse.success(data: list);
    } catch (e) {
      debugPrint('[AuthRepo] GET EDU SYSTEMS ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 8: Delete student account
  Future<ApiResponse> deleteStudentAccount({required String mobile}) async {
    try {
      final response = await _client.postJson(
        ApiConstants.deleteStudentAccount,
        data: {'mobile': mobile.normalizedMobile},
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return ApiResponse.fromJson(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API 9: Forgot password
  Future<ApiResponse> forgotPassword({required String mobile}) async {
    try {
      final response = await _client.postJson(
        ApiConstants.forgotPassword,
        data: {'mobile': mobile.normalizedMobile},
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return ApiResponse.fromJson(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }
}

/// Provider for AuthRepository
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(DioClient.instance);
});
