import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';

/// Repository for Class-related API calls
class ClassesRepository {
  final DioClient _dio;

  ClassesRepository(this._dio);

  /// API #24 — OgsAttendanceCall
  Future<ApiResponse<List<Map<String, dynamic>>>> getAttendanceHistory({
    required int studentId,
    required int classId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.attendanceHistory,
        data: {'student_id': studentId, 'class_id': classId},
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
      debugPrint('[ClassesRepo] attendanceHistory ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #25 — OgsWalletTransactionsCall
  /// `classId` is optional: omit it to get the entire wallet ledger across
  /// every class for the student (backend supports this since the May'26 fix).
  Future<ApiResponse<List<Map<String, dynamic>>>> getWalletTransactions({
    required int studentId,
    int? classId,
  }) async {
    try {
      final body = <String, dynamic>{'student_id': studentId};
      if (classId != null) body['class_id'] = classId;
      final response = await _dio.postJson(
        ApiConstants.walletTransactions,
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
      debugPrint('[ClassesRepo] walletTransactions ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #23 — OgsWalletRequestDataCall
  /// `classId` is optional: omit it to get every wallet request for the
  /// student across all classes (including rejected ones whose class was
  /// never registered).
  Future<ApiResponse<List<Map<String, dynamic>>>> getWalletRequestData({
    required int studentId,
    int? classId,
  }) async {
    try {
      final body = <String, dynamic>{'student_id': studentId};
      if (classId != null) body['class_id'] = classId;
      final response = await _dio.postJson(
        ApiConstants.walletRequestData,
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
      debugPrint('[ClassesRepo] walletRequestData ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #27 — OgsgetClassGroupCall — returns raw JSON array
  Future<ApiResponse<List<String>>> getClassGroup({
    required int classId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.classGroup,
        data: {'class_id': classId},
      );

      final rawData = response.data;
      List<dynamic> jsonList;
      if (rawData is List) {
        jsonList = rawData;
      } else if (rawData is Map) {
        final mapData = Map<String, dynamic>.from(rawData);
        jsonList = mapData['data'] is List ? mapData['data'] as List : [];
      } else {
        jsonList = [];
      }

      final groups = jsonList
          .map((e) => (e is Map ? e['class_group']?.toString() : e?.toString()) ?? '')
          .where((g) => g.isNotEmpty)
          .toList();
      return ApiResponse.success(data: groups);
    } catch (e) {
      debugPrint('[ClassesRepo] getClassGroup ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #28 — OgsgetClassGroupStudentCall — returns raw JSON array
  Future<ApiResponse<List<String>>> getClassGroupStudent({
    required int classId,
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.classGroupStudent,
        data: {'class_id': classId, 'student_id': studentId},
      );

      final rawData = response.data;
      List<dynamic> jsonList;
      if (rawData is List) {
        jsonList = rawData;
      } else if (rawData is Map) {
        final mapData = Map<String, dynamic>.from(rawData);
        jsonList = mapData['data'] is List ? mapData['data'] as List : [];
      } else {
        jsonList = [];
      }

      final groups = jsonList
          .map((e) => (e is Map ? e['class_group']?.toString() : e?.toString()) ?? '')
          .where((g) => g.isNotEmpty)
          .toList();
      return ApiResponse.success(data: groups);
    } catch (e) {
      debugPrint('[ClassesRepo] getClassGroupStudent ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// Universal receipt — POST /mobile_universal_receipt
  /// Response: { "state": "success", "receipt": { ... } }
  Future<ApiResponse<Map<String, dynamic>>> getUniversalReceipt({
    required String receiptType,
    required int recordId,
  }) async {
    try {
      debugPrint('[ClassesRepo] universalReceipt REQUEST: receipt_type=$receiptType, record_id=$recordId');
      final response = await _dio.postJson(
        ApiConstants.universalReceipt,
        data: {'receipt_type': receiptType, 'record_id': recordId},
      );

      debugPrint('[ClassesRepo] universalReceipt RAW response.data type: ${response.data.runtimeType}');
      debugPrint('[ClassesRepo] universalReceipt RAW response.data: ${response.data}');

      final map = DioClient.parseResponseMap(response.data);
      if (DioClient.isSuccessResponse(map)) {
        // The receipt data lives under the "receipt" key
        final receipt = map!['receipt'];
        debugPrint('[ClassesRepo] universalReceipt receipt type: ${receipt.runtimeType}');
        if (receipt is Map) {
          final result = Map<String, dynamic>.from(receipt);
          debugPrint('[ClassesRepo] universalReceipt receipt keys: ${result.keys.toList()}');
          return ApiResponse.success(data: result);
        }
        debugPrint('[ClassesRepo] universalReceipt receipt is NOT a Map: ${receipt.runtimeType}');
        return ApiResponse.failure(message: 'Unexpected receipt format');
      }

      debugPrint('[ClassesRepo] universalReceipt NOT success. state: ${map?['state']}');
      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e) {
      debugPrint('[ClassesRepo] universalReceipt ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }
}

final classesRepositoryProvider = Provider<ClassesRepository>((ref) {
  return ClassesRepository(DioClient.instance);
});
