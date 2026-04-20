import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';

/// Repository for Instructor & Payment-request API calls
class InstructorRepository {
  final DioClient _dio;

  InstructorRepository(this._dio);

  // ──────────────── Instructor APIs ────────────────

  /// Get all instructors
  Future<ApiResponse<List<Map<String, dynamic>>>> getInstructors() async {
    try {
      final response = await _dio.postJson(ApiConstants.getInstructors);

      final map = DioClient.parseResponseMap(response.data);
      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        final items = dataList
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        return ApiResponse.success(data: items);
      }

      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e) {
      debugPrint('[InstructorRepo] getInstructors ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Get classes for a specific instructor
  Future<ApiResponse<List<Map<String, dynamic>>>> getInstructorClasses({
    required int instructorId,
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.getInstructorClasses,
        data: {
          'instructor_id': instructorId,
          'student_id': studentId,
        },
      );

      final map = DioClient.parseResponseMap(response.data);
      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        final items = dataList
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        return ApiResponse.success(data: items);
      }

      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e) {
      debugPrint('[InstructorRepo] getInstructorClasses ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Get all instructors with their nested classes in a single call.
  /// Replaces the N+1 pattern of getInstructors() + getInstructorClasses() × N.
  Future<ApiResponse<List<Map<String, dynamic>>>>
      getInstructorsWithClasses({
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.getInstructorsWithClasses,
        data: {'student_id': studentId},
      );

      final map = DioClient.parseResponseMap(response.data);
      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        final items = dataList
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        return ApiResponse.success(data: items);
      }

      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e) {
      debugPrint('[InstructorRepo] getInstructorsWithClasses ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  // ──────────────── Payment Request APIs ────────────────

  /// Submit a payment request (MULTIPART)
  Future<ApiResponse<Map<String, dynamic>>> addPaymentRequest({
    required int classId,
    required int studentId,
    required String moneyPaid,
    required String notes,
    required String transactionStatus,
    required String transactionDate,
    required String transactionReference,
    required File instaPayImage,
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
        'instapay_image': await MultipartFile.fromFile(
          instaPayImage.path,
          filename: 'instapay_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      };

      final response = await _dio.postMultipart(
        ApiConstants.addPaymentRequest,
        formData: FormData.fromMap(formMap),
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      final reason = map?['reason']?.toString() ?? map?['message']?.toString();
      return ApiResponse.failure(message: reason);
    } catch (e) {
      debugPrint('[InstructorRepo] addPaymentRequest ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Get payment request history for a student
  Future<ApiResponse<List<Map<String, dynamic>>>> getPaymentRequestData({
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.paymentRequestData,
        data: {'student_id': studentId},
      );

      final map = DioClient.parseResponseMap(response.data);
      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        final items = dataList
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        return ApiResponse.success(data: items);
      }

      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e) {
      debugPrint('[InstructorRepo] getPaymentRequestData ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }
}

final instructorRepositoryProvider = Provider<InstructorRepository>((ref) {
  return InstructorRepository(DioClient.instance);
});
