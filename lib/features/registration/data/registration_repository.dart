import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/class_model.dart';

/// Repository for Registration-related API calls
class RegistrationRepository {
  final DioClient _dio;

  RegistrationRepository(this._dio);

  /// API #12 - OgsOpenedRegisterationCall
  Future<ApiResponse<List<ClassModel>>> getOpenedRegistrations({
    required String educationalSystem,
    required String search,
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.openRegistration,
        data: {
          'educational_system': educationalSystem,
          'search': search,
          'student_id': studentId,
        },
      );

      debugPrint('[RegRepo] openReg raw type=${response.data.runtimeType}');
      final map = DioClient.parseResponseMap(response.data);

      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        debugPrint('[RegRepo] openReg classes count=${dataList.length}');
        final classes = dataList
            .map((e) => ClassModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        return ApiResponse.success(data: classes);
      }

      debugPrint('[RegRepo] openReg FAILED: map=$map');
      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e, st) {
      debugPrint('[RegRepo] openReg ERROR: $e\n$st');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #13 - OgsRequestStatusCall
  Future<ApiResponse<List<ClassModel>>> getRequestStatus({
    required String educationalSystem,
    required String search,
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.requestStatus,
        data: {
          'educational_system': educationalSystem,
          'search': search,
          'student_id': studentId,
        },
      );

      final map = DioClient.parseResponseMap(response.data);

      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        debugPrint('[RegRepo] requestStatus count=${dataList.length}');
        final classes = dataList
            .map((e) => ClassModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        return ApiResponse.success(data: classes);
      }

      debugPrint('[RegRepo] requestStatus FAILED: map=$map');
      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e, st) {
      debugPrint('[RegRepo] requestStatus ERROR: $e\n$st');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #16 - OgsRequestRegisterationCall (MULTIPART)
  Future<ApiResponse<Map<String, dynamic>>> requestRegistration({
    required int classId,
    required int studentId,
    required String moneyPaid,
    required String notes,
    required String transactionStatus,
    required String transactionDate,
    required String transactionReference,
    required String classGroup,
    File? instaPayImage,
  }) async {
    try {
      final formMap = <String, dynamic>{
        'class_id': classId,
        'student_id': studentId,
        'money_paid': moneyPaid,
        'notes': notes,
        'transaction_status': transactionStatus,
        'transaction_date': transactionDate,
        'transaction_reference': transactionReference,
        'class_group': classGroup,
      };

      if (instaPayImage != null) {
        formMap['instapay_image'] = await MultipartFile.fromFile(
          instaPayImage.path,
          filename: 'instapay_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
      }

      final response = await _dio.postMultipart(
        ApiConstants.requestRegistration,
        formData: FormData.fromMap(formMap),
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      final reason = map?['reason']?.toString() ?? 'Request failed';
      return ApiResponse.failure(message: reason);
    } catch (e) {
      debugPrint('[RegRepo] requestRegistration ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #17 - OgsaddRegisterationCall (JSON)
  Future<ApiResponse<Map<String, dynamic>>> addRegistration({
    required int classId,
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.addRegistration,
        data: {
          'class_id': classId,
          'student_id': studentId,
        },
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      final reason = map?['reason']?.toString() ?? 'Request failed';
      return ApiResponse.failure(message: reason);
    } catch (e) {
      debugPrint('[RegRepo] addRegistration ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #18 - OgscancelRequestCall
  Future<ApiResponse<Map<String, dynamic>>> cancelRequest({
    required int pendingRegistrationId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.cancelRequest,
        data: {'pending_registeration_id': pendingRegistrationId},
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      final reason = map?['reason']?.toString() ?? 'Cancel failed';
      return ApiResponse.failure(message: reason);
    } catch (e) {
      debugPrint('[RegRepo] cancelRequest ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }
}

final registrationRepositoryProvider = Provider<RegistrationRepository>((ref) {
  return RegistrationRepository(DioClient.instance);
});
