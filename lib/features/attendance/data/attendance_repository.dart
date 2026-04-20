import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/instapay_account_model.dart';

/// Repository for Attendance-related API calls
class AttendanceRepository {
  final DioClient _dio;

  AttendanceRepository(this._dio);

  /// API #29 - OgsGetInstaPayAccountsCall (GET) — returns raw JSON array
  Future<ApiResponse<List<InstaPayAccountModel>>> getInstaPayAccounts() async {
    try {
      final response = await _dio.get(ApiConstants.getInstaPayAccounts);

      // API 29 returns a raw JSON array, not {state, data} structure
      final rawData = response.data;
      List<dynamic> jsonList;
      if (rawData is List) {
        jsonList = rawData;
      } else if (rawData is Map) {
        // If wrapped in {data: [...]}, extract it
        final mapData = Map<String, dynamic>.from(rawData);
        jsonList = mapData['data'] is List ? mapData['data'] as List : [];
      } else {
        jsonList = [];
      }

      final accounts = jsonList
          .map((e) => InstaPayAccountModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return ApiResponse.success(data: accounts);
    } catch (e) {
      debugPrint('[AttendanceRepo] getInstaPayAccounts ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Parse InstaPay screenshot via OCR — extracts amount, date, reference
  Future<ApiResponse<Map<String, dynamic>>> parseInstapayImage({
    required File imageFile,
    required int studentId,
    required int classId,
  }) async {
    try {
      final formData = FormData.fromMap({
        'student_id': studentId,
        'class_id': classId,
        'instapay_image': await MultipartFile.fromFile(
          imageFile.path,
          filename: 'instapay_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      });

      final response = await _dio.postMultipart(
        ApiConstants.parseInstapayImage,
        formData: formData,
      );

      final map = DioClient.parseResponseMap(response.data);
      debugPrint('[AttendanceRepo] parseImage response: $map');

      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      return ApiResponse.failure(message: map?['error']?.toString() ?? 'Parse failed');
    } catch (e) {
      debugPrint('[AttendanceRepo] parseInstapayImage ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #14 - OgsRequestAttendanceCall (MULTIPART)
  Future<ApiResponse<Map<String, dynamic>>> requestAttendance({
    required int classId,
    required int studentId,
    required String moneyPaid,
    required String classGroup,
    required String notes,
    required String sessionPrice,
    required String transactionStatus,
    required String transactionDate,
    required String transactionReference,
    File? instaPayImage,
  }) async {
    try {
      final formMap = <String, dynamic>{
        'class_id': classId,
        'student_id': studentId,
        'money_paid': moneyPaid,
        'class_group': classGroup,
        'notes': notes,
        'session_price': sessionPrice,
        'transaction_status': transactionStatus,
        'transaction_date': transactionDate,
        'transaction_reference': transactionReference,
      };

      if (instaPayImage != null) {
        formMap['instapay_image'] = await MultipartFile.fromFile(
          instaPayImage.path,
          filename: 'instapay_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
      }

      final response = await _dio.postMultipart(
        ApiConstants.requestAttendance,
        formData: FormData.fromMap(formMap),
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      final reason = map?['reason']?.toString() ?? map?['message']?.toString();
      return ApiResponse.failure(message: reason);
    } catch (e) {
      debugPrint('[AttendanceRepo] requestAttendance ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #22 - OgsAttendanceRequestDataCall
  Future<ApiResponse<List<Map<String, dynamic>>>> getAttendanceRequestData({
    required int studentId,
    int? limit,
    int? classId,
  }) async {
    try {
      final body = <String, dynamic>{'student_id': studentId};
      if (limit != null) body['limit'] = limit;
      if (classId != null) body['class_id'] = classId;
      final response = await _dio.postJson(
        ApiConstants.attendanceRequestData,
        data: body,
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
      debugPrint('[AttendanceRepo] getAttendanceRequestData ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(DioClient.instance);
});
