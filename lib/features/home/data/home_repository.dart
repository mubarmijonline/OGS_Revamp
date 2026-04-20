import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/class_model.dart';

/// Repository for Home / Dashboard API calls
class HomeRepository {
  final DioClient _dio;

  HomeRepository(this._dio);

  /// API #10 — OgsRegisteredClassesCall
  Future<ApiResponse<List<ClassModel>>> getRegisteredClasses({
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.registeredClasses,
        data: {'student_id': studentId},
      );

      debugPrint('[HomeRepo] registered raw type=${response.data.runtimeType}');
      final map = DioClient.parseResponseMap(response.data);

      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        debugPrint('[HomeRepo] registered count=${dataList.length}');
        final classes = dataList
            .map((e) => ClassModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        return ApiResponse.success(data: classes);
      }

      debugPrint('[HomeRepo] registered FAILED: map=$map');
      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e, st) {
      debugPrint('[HomeRepo] registered ERROR: $e\n$st');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #11 — OgsAttendanceRegisterationCall
  Future<ApiResponse<List<ClassModel>>> getAttendanceClasses({
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.attendanceRegisteredClasses,
        data: {'student_id': studentId},
      );

      debugPrint('[HomeRepo] attendance raw type=${response.data.runtimeType}');
      final map = DioClient.parseResponseMap(response.data);

      if (DioClient.isSuccessResponse(map)) {
        final dataList = DioClient.extractDataList(map!);
        debugPrint('[HomeRepo] attendance count=${dataList.length}');
        final classes = dataList
            .map((e) => ClassModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        return ApiResponse.success(data: classes);
      }

      debugPrint('[HomeRepo] attendance FAILED: map=$map');
      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e, st) {
      debugPrint('[HomeRepo] attendance ERROR: $e\n$st');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #20 — OgsRecentAttendanceCall
  Future<ApiResponse<List<Map<String, dynamic>>>> getRecentAttendance({
    required int studentId,
    int? limit,
  }) async {
    try {
      final body = <String, dynamic>{'student_id': studentId};
      if (limit != null) body['limit'] = limit;
      final response = await _dio.postJson(
        ApiConstants.recentAttendance,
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
      debugPrint('[HomeRepo] recentAttendance ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// POST /mobile_student_receipts — student receipts list
  Future<ApiResponse<List<Map<String, dynamic>>>> getStudentReceipts({
    required int studentId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.studentReceipts,
        data: {'student_id': studentId},
      );

      final map = DioClient.parseResponseMap(response.data);
      if (DioClient.isSuccessResponse(map)) {
        final receipts = map!['receipts'];
        if (receipts is List) {
          final items = receipts
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          return ApiResponse.success(data: items);
        }
        return ApiResponse.success(data: []);
      }

      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e) {
      debugPrint('[HomeRepo] studentReceipts ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #13 — OgsWalletBalanceCall
  Future<ApiResponse<int>> getWalletBalance({
    required int studentId,
    required int classId,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.walletBalance,
        data: {'student_id': studentId, 'class_id': classId},
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null) {
        final raw = map['balance'];
        final balance = (raw is num)
            ? raw.toInt()
            : int.tryParse(raw?.toString() ?? '0') ?? 0;
        return ApiResponse.success(data: balance);
      }

      return ApiResponse.failure(message: 'Invalid response');
    } catch (e) {
      debugPrint('[HomeRepo] walletBalance ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }
}

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HomeRepository(DioClient.instance);
});
