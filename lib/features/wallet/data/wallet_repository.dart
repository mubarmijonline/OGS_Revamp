import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';

/// Repository for Wallet-related API calls
class WalletRepository {
  final DioClient _dio;

  WalletRepository(this._dio);

  /// API #15 - OgsRequestWalletRequestCall (MULTIPART)
  Future<ApiResponse<Map<String, dynamic>>> requestWallet({
    required int classId,
    required int studentId,
    required String moneyPaid,
    required String notes,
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
        'notes': notes,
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
        ApiConstants.requestWallet,
        formData: FormData.fromMap(formMap),
      );

      final map = DioClient.parseResponseMap(response.data);
      if (map != null && map['state'] == 'success') {
        return ApiResponse.success(data: map);
      }

      final reason = map?['reason']?.toString() ?? map?['message']?.toString();
      return ApiResponse.failure(message: reason);
    } catch (e) {
      debugPrint('[WalletRepo] requestWallet ERROR: $e');
      return ApiResponse.failure(message: e.toString());
    }
  }
}

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return WalletRepository(DioClient.instance);
});
