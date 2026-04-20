import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/extensions.dart';
/// Repository for Profile-related API calls
class ProfileRepository {
  final DioClient _dio;

  ProfileRepository(this._dio);

  /// API #2 — OgsChangePasswordCall
  Future<ApiResponse<Map<String, dynamic>>> changePassword({
    required String mobile,
    required String password,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.changePassword,
        data: {'mobile': mobile.normalizedMobile, 'password': password},
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      return ApiResponse.failure(message: map?['message']?.toString());
    } catch (e) {
      debugPrint('[ProfileRepo] changePassword ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }

  /// API #19 — OgsChooseStudentCall
  Future<ApiResponse<List<Map<String, dynamic>>>> getParentStudents({
    required String parentMobile,
  }) async {
    try {
      final response = await _dio.postJson(
        ApiConstants.chooseStudents,
        data: {'parent_mobile': parentMobile},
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
      debugPrint('[ProfileRepo] parentStudents ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(DioClient.instance);
});
