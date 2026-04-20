/// Typed API response wrapper
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final String? state;
  final String? reason;

  const ApiResponse({
    required this.success,
    this.data,
    this.message,
    this.state,
    this.reason,
  });

  factory ApiResponse.fromJson(
    Map<String, dynamic> json, {
    T Function(dynamic)? fromData,
  }) {
    final state = json['state']?.toString();
    // Consider success if state=='success' OR if there's data and no failure state
    final isSuccess = state == 'success' || (state == null && json.containsKey('data'));

    // Some endpoints return data nested under 'data', others put fields at root
    final nestedData = json['data'];
    final effectiveData = nestedData ?? json;

    return ApiResponse(
      success: isSuccess,
      state: state,
      message: json['message']?.toString(),
      reason: json['reason']?.toString(),
      data: fromData != null ? fromData(effectiveData) : effectiveData as T?,
    );
  }

  factory ApiResponse.success({T? data, String? message}) {
    return ApiResponse(
      success: true,
      data: data,
      message: message,
      state: 'success',
    );
  }

  factory ApiResponse.failure({String? message, String? reason}) {
    return ApiResponse(
      success: false,
      message: message ?? 'Something went wrong',
      reason: reason,
      state: 'fail',
    );
  }
}
