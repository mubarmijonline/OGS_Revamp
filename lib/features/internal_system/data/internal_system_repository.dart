import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';

/// Repository for internal system API calls
class InternalSystemRepository {
  final DioClient _client;

  InternalSystemRepository(this._client);

  /// Internal system login
  /// API: POST /login_internal_mobileapp
  /// Body: { username, password }
  /// Response: { state, username, code, admin_flag, center_name, roles }
  Future<ApiResponse<Map<String, dynamic>>> login({
    required String username,
    required String password,
  }) async {
    debugPrint('[InternalSystemRepo] LOGIN → username: $username');
    try {
      final response = await _client.postJson(
        ApiConstants.loginInternal,
        data: {
          'username': username,
          'password': password,
        },
      );
      debugPrint('[InternalSystemRepo] LOGIN RAW response type: ${response.data.runtimeType}');
      debugPrint('[InternalSystemRepo] LOGIN RAW response: ${response.data}');
      debugPrint('[InternalSystemRepo] LOGIN status code: ${response.statusCode}');
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(
            message: 'Invalid response from server');
      }
      final state = map['state']?.toString() ?? '';
      if (state == 'success') {
        return ApiResponse.success(
          data: map,
          message: 'Login successful',
        );
      } else {
        final reason = map['reason']?.toString() ?? 'Login failed';
        return ApiResponse.failure(message: reason);
      }
    } catch (e) {
      debugPrint('[InternalSystemRepo] LOGIN ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Register FCM token for internal system user (isolated from student DB)
  /// API: POST /internal_register_fcm_token
  /// Body: { username, fcm_token, device_type }
  Future<ApiResponse<Map<String, dynamic>>> registerFcmToken({
    required String username,
    required String fcmToken,
    required String deviceType,
  }) async {
    debugPrint('[InternalSystemRepo] REGISTER FCM → username: $username');
    try {
      final response = await _client.postJson(
        ApiConstants.internalRegisterFcm,
        data: {
          'username': username,
          'fcm_token': fcmToken,
          'device_type': deviceType,
        },
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      debugPrint('[InternalSystemRepo] REGISTER FCM ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Unregister FCM token for internal system user on logout
  /// API: POST /internal_unregister_fcm_token
  /// Body: { username, fcm_token }
  Future<ApiResponse<Map<String, dynamic>>> unregisterFcmToken({
    required String username,
    required String fcmToken,
  }) async {
    debugPrint('[InternalSystemRepo] UNREGISTER FCM → username: $username');
    try {
      final response = await _client.postJson(
        ApiConstants.internalUnregisterFcm,
        data: {
          'username': username,
          'fcm_token': fcmToken,
        },
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      debugPrint('[InternalSystemRepo] UNREGISTER FCM ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Confirm attendance via QR scan or manual input
  /// API: POST /mobile_confirm_attendance?confirm_attendance_request
  /// Body: { request_id, mobile_flag, username }
  Future<ApiResponse<Map<String, dynamic>>> confirmAttendance({
    required String requestId,
    required String username,
  }) async {
    debugPrint('[InternalSystemRepo] CONFIRM ATTENDANCE → requestId: $requestId');
    try {
      final response = await _client.postJson(
        ApiConstants.confirmAttendance,
        data: {
          'request_id': requestId,
          'mobile_flag': true,
          'username': username,
        },
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      debugPrint('[InternalSystemRepo] CONFIRM ATTENDANCE ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Validate attendance before confirming — returns student, class, financial info
  /// API: POST /mobile_validate_attendance
  /// Body: { request_id: "{attendance_request_id}__{student_id}" }
  Future<ApiResponse<Map<String, dynamic>>> validateAttendance({
    required String requestId,
  }) async {
    debugPrint('[InternalSystemRepo] VALIDATE ATTENDANCE → requestId: $requestId');
    try {
      final response = await _client.postJson(
        ApiConstants.validateAttendance,
        data: {'request_id': requestId},
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      debugPrint('[InternalSystemRepo] VALIDATE ATTENDANCE ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Get student data by scanning QR (student ID)
  /// Uses the registered classes endpoint to fetch student info
  Future<ApiResponse<Map<String, dynamic>>> getStudentData({
    required int studentId,
  }) async {
    debugPrint('[InternalSystemRepo] GET STUDENT DATA → studentId: $studentId');
    try {
      final response = await _client.postJson(
        ApiConstants.registeredClasses,
        data: {'student_id': studentId},
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      debugPrint('[InternalSystemRepo] GET STUDENT DATA ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Get detailed student classes (internal management)
  /// API: POST /mobile_internal_student_classes?postman&code=X&name=Y
  /// Body: { student_id: "ID" }
  /// Returns classes with attendance_history, wallet_transactions, etc.
  Future<ApiResponse<Map<String, dynamic>>> getInternalStudentClasses({
    required int studentId,
    required int code,
    required String name,
  }) async {
    debugPrint('[InternalSystemRepo] GET INTERNAL STUDENT CLASSES → studentId: $studentId');
    try {
      final response = await _client.postJson(
        '${ApiConstants.internalStudentClasses}&code=$code&name=${Uri.encodeComponent(name)}',
        data: {'student_id': '$studentId'},
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.success(data: map);
    } catch (e) {
      debugPrint('[InternalSystemRepo] GET INTERNAL STUDENT CLASSES ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Get pending requests (registration, attendance, wallet) for approval
  /// API: POST /mobile_internal_pending_requests?postman
  Future<ApiResponse<Map<String, dynamic>>> getPendingRequests() async {
    debugPrint('[InternalSystemRepo] GET PENDING REQUESTS');
    try {
      final response = await _client.postJson(
        ApiConstants.internalPendingRequests,
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      debugPrint('[InternalSystemRepo] GET PENDING REQUESTS ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Approve a pending request
  /// API: POST /mobile_internal_approve_request?postman
  /// Body: { request_id, request_type }
  Future<ApiResponse<Map<String, dynamic>>> approveRequest({
    required int requestId,
    required String requestType,
  }) async {
    debugPrint('[InternalSystemRepo] APPROVE REQUEST → id: $requestId, type: $requestType');
    try {
      final response = await _client.postJson(
        ApiConstants.internalApproveRequest,
        data: {
          'request_id': requestId,
          'request_type': requestType,
        },
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      debugPrint('[InternalSystemRepo] APPROVE REQUEST ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Reject a pending request
  /// API: POST /mobile_internal_reject_request?postman
  /// Body: { request_id, request_type }
  Future<ApiResponse<Map<String, dynamic>>> rejectRequest({
    required int requestId,
    required String requestType,
  }) async {
    try {
      final response = await _client.postJson(
        ApiConstants.internalRejectRequest,
        data: {
          'request_id': requestId,
          'request_type': requestType,
        },
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.fromJson(
        map,
        fromData: (data) =>
            data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      );
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────────────────────────────────────────────────────
  //  CLASSES MANAGEMENT
  // ──────────────────────────────────────────────────────────────

  /// GET /class_data — all classes for this center
  Future<ApiResponse<List<dynamic>>> getClassesData({required int code}) async {
    try {
      final response = await _client.get('${ApiConstants.internalClassData}&code=$code');
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) {
        return ApiResponse.failure(message: 'Invalid response');
      }
      return ApiResponse.success(data: DioClient.extractDataList(map));
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /change_display_name_class?class_id=X&display_name=Y
  Future<ApiResponse<Map<String, dynamic>>> changeDisplayName({
    required int classId,
    required String displayName,
    required int code,
  }) async {
    try {
      final path =
          '${ApiConstants.internalChangeDisplayName}&class_id=$classId&display_name=${Uri.encodeComponent(displayName)}&code=$code';
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /change_class_details — form/json body
  Future<ApiResponse<Map<String, dynamic>>> changeClassDetails({
    required int classId,
    required String details,
    required int code,
  }) async {
    try {
      final response = await _client.postJson(
        '${ApiConstants.internalChangeClassDetails}&code=$code',
        data: {'class_id': classId, 'details': details},
      );
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /change_class_min_class_fees?class_id=X&min_class_fees=Y
  Future<ApiResponse<Map<String, dynamic>>> changeMinClassFees({
    required int classId,
    required int minClassFees,
    required int code,
  }) async {
    try {
      final path =
          '${ApiConstants.internalChangeMinFees}&class_id=$classId&min_class_fees=$minClassFees&code=$code';
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /change_class_registeration_flag?class_id=X&flag=0|1
  Future<ApiResponse<Map<String, dynamic>>> changeRegistrationFlag({
    required int classId,
    required bool enable,
    required int code,
  }) async {
    try {
      final path =
          '${ApiConstants.internalChangeRegFlag}&class_id=$classId&flag=${enable ? 1 : 0}&code=$code';
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /change_class_mobile_app_flag?class_id=X&flag=0|1
  Future<ApiResponse<Map<String, dynamic>>> changeMobileAppFlag({
    required int classId,
    required bool enable,
    required int code,
  }) async {
    try {
      final path =
          '${ApiConstants.internalChangeMobileFlag}&class_id=$classId&flag=${enable ? 1 : 0}&code=$code';
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────────────────────────────────────────────────────
  //  REGISTRATION REQUESTS
  // ──────────────────────────────────────────────────────────────

  /// GET /request_registeration_mobileApp_data
  Future<ApiResponse<List<dynamic>>> getRegistrationRequests({required int code}) async {
    try {
      final response =
          await _client.get('${ApiConstants.internalRegRequestsData}&code=$code');
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return ApiResponse.success(data: DioClient.extractDataList(map));
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /approve_registeration_request?pending_registeration_id=X&flag=0|1
  Future<ApiResponse<Map<String, dynamic>>> approveRegistration({
    required int pendingRegisterationId,
    required bool approve,
    int centerSharePlus = 0,
    int instructorSharePlus = 0,
    required int code,
    required String username,
  }) async {
    try {
      var path =
          '${ApiConstants.internalApproveRegistration}&pending_registeration_id=$pendingRegisterationId&flag=${approve ? 1 : 0}&code=$code&username=${Uri.encodeComponent(username)}';
      if (approve) {
        path +=
            '&center_share_plus=$centerSharePlus&instructor_share_plus=$instructorSharePlus';
      }
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────────────────────────────────────────────────────
  //  ATTENDANCE REQUESTS
  // ──────────────────────────────────────────────────────────────

  /// GET /mobile_internal_attendance_subjects?code=X&date=Y
  Future<ApiResponse<List<dynamic>>> getAttendanceSubjects({
    required String date,
    required int code,
  }) async {
    try {
      final path = '${ApiConstants.internalAttSubjects}&code=$code&date=${Uri.encodeComponent(date)}';
      final response = await _client.get(path);
      if (response.data is List) {
        return ApiResponse.success(data: response.data as List);
      }
      final map = DioClient.parseResponseMap(response.data);
      if (map != null) {
        return ApiResponse.success(data: DioClient.extractDataList(map));
      }
      return ApiResponse.failure(message: 'Invalid response');
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// GET /mobile_internal_attendance_requests?code=X&class_id=Y&date=Z
  Future<ApiResponse<List<dynamic>>> getAttendanceRequests({
    required String date,
    required String classId,
    required int code,
  }) async {
    try {
      final path =
          '${ApiConstants.internalAttRequestsData}&code=$code&class_id=${Uri.encodeComponent(classId)}&date=${Uri.encodeComponent(date)}';
      final response = await _client.get(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return ApiResponse.success(data: DioClient.extractDataList(map));
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /request_attendance?add_attendance_request&attendance_request_id=X&flag=0|1
  Future<ApiResponse<Map<String, dynamic>>> approveAttendance({
    required int attendanceRequestId,
    required bool approve,
    required int code,
    required String username,
  }) async {
    try {
      final path =
          '${ApiConstants.internalApproveAtt}&attendance_request_id=$attendanceRequestId&flag=${approve ? 1 : 0}&code=$code&username=${Uri.encodeComponent(username)}';
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────────────────────────────────────────────────────
  //  WALLET REQUESTS
  // ──────────────────────────────────────────────────────────────

  /// GET /mobile_internal_wallet_subjects?code=X&date=Y
  Future<ApiResponse<List<dynamic>>> getWalletSubjects({
    required String date,
    required int code,
  }) async {
    try {
      final path = '${ApiConstants.internalWalletSubjects}&code=$code&date=${Uri.encodeComponent(date)}';
      final response = await _client.get(path);
      if (response.data is List) {
        return ApiResponse.success(data: response.data as List);
      }
      final map = DioClient.parseResponseMap(response.data);
      if (map != null) {
        return ApiResponse.success(data: DioClient.extractDataList(map));
      }
      return ApiResponse.failure(message: 'Invalid response');
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// GET /mobile_internal_wallet_requests?code=X&class_id=Y&date=Z
  Future<ApiResponse<List<dynamic>>> getWalletRequests({
    required String date,
    required String classId,
    required int code,
  }) async {
    try {
      final path =
          '${ApiConstants.internalWalletRequestsData}&code=$code&class_id=${Uri.encodeComponent(classId)}&date=${Uri.encodeComponent(date)}';
      final response = await _client.get(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return ApiResponse.success(data: DioClient.extractDataList(map));
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /request_wallet?add_wallet_transactiont&wallet_request_id=X&flag=0|1&...
  Future<ApiResponse<Map<String, dynamic>>> approveWallet({
    required int walletRequestId,
    required bool approve,
    int centerSharePlus = 0,
    int instructorSharePlus = 0,
    String declineReason = '',
    required int code,
    required String username,
  }) async {
    try {
      var path =
          '${ApiConstants.internalApproveWallet}&wallet_request_id=$walletRequestId&flag=${approve ? 1 : 0}&code=$code&username=${Uri.encodeComponent(username)}';
      if (approve) {
        path +=
            '&center_share_plus=$centerSharePlus&instructor_share_plus=$instructorSharePlus';
      } else if (declineReason.isNotEmpty) {
        path += '&decline_reason=${Uri.encodeComponent(declineReason)}';
      }
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────────────────────────────────────────────────────
  //  PAYMENT REQUESTS
  // ──────────────────────────────────────────────────────────────

  /// GET /payment_request_subject?date=X
  Future<ApiResponse<List<dynamic>>> getPaymentSubjects({
    required String date,
    required int code,
  }) async {
    try {
      final path = '${ApiConstants.internalPaymentSubjects}&date=${Uri.encodeComponent(date)}&code=$code';
      final response = await _client.get(path);
      if (response.data is List) {
        return ApiResponse.success(data: response.data as List);
      }
      final map = DioClient.parseResponseMap(response.data);
      if (map != null) {
        return ApiResponse.success(data: DioClient.extractDataList(map));
      }
      return ApiResponse.failure(message: 'Invalid response');
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// GET /request_payment_mobileApp_data?date=X&class_id=Y
  Future<ApiResponse<List<dynamic>>> getPaymentRequests({
    required String date,
    required String classId,
    required int code,
  }) async {
    try {
      final path =
          '${ApiConstants.internalPaymentRequestsData}&date=${Uri.encodeComponent(date)}&class_id=${Uri.encodeComponent(classId)}&code=$code';
      final response = await _client.get(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return ApiResponse.success(data: DioClient.extractDataList(map));
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /request_payment?add_payment_transaction&payment_request_id=X&flag=0|1&...
  Future<ApiResponse<Map<String, dynamic>>> approvePayment({
    required int paymentRequestId,
    required bool approve,
    int centerSharePlus = 0,
    int instructorSharePlus = 0,
    String declineReason = '',
    required int code,
    required String username,
  }) async {
    try {
      var path =
          '${ApiConstants.internalApprovePayment}&payment_request_id=$paymentRequestId&flag=${approve ? 1 : 0}&code=$code&username=${Uri.encodeComponent(username)}';
      if (approve) {
        path +=
            '&center_share_plus=$centerSharePlus&instructor_share_plus=$instructorSharePlus';
      } else if (declineReason.isNotEmpty) {
        path += '&decline_reason=${Uri.encodeComponent(declineReason)}';
      }
      final response = await _client.postJson(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      return _wrapMap(map);
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────────────────────────────────────────────────────
  //  PENDING COUNTS
  // ──────────────────────────────────────────────────────────────

  /// GET /mobile_internal_pending_counts?postman&code=X
  /// Returns { state, reg_count, att_count, wallet_count, payment_count, total_pending }
  Future<ApiResponse<Map<String, dynamic>>> getPendingCounts({
    required int code,
  }) async {
    try {
      final path = '${ApiConstants.internalPendingCounts}&code=$code';
      final response = await _client.get(path);
      final map = DioClient.parseResponseMap(response.data);
      if (map == null) return ApiResponse.failure(message: 'Invalid response');
      final state = map['state']?.toString() ?? '';
      if (state == 'success') {
        return ApiResponse.success(data: map);
      }
      return ApiResponse.failure(message: map['reason']?.toString() ?? 'Failed');
    } catch (e) {
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────────────────────────────────────────────────────
  //  HELPER
  // ──────────────────────────────────────────────────────────────

  ApiResponse<Map<String, dynamic>> _wrapMap(Map<String, dynamic> map) {
    return ApiResponse.fromJson(
      map,
      fromData: (data) =>
          data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
    );
  }
}

final internalSystemRepositoryProvider =
    Provider<InternalSystemRepository>((ref) {
  return InternalSystemRepository(DioClient.instance);
});
