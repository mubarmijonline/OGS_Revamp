import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Auth state for managing login flow
enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

class AuthState {
  final AuthStatus status;
  final String? errorMessage;
  final Map<String, dynamic>? loginData;
  final String? waCode;

  const AuthState({
    this.status = AuthStatus.initial,
    this.errorMessage,
    this.loginData,
    this.waCode,
  });

  AuthState copyWith({
    AuthStatus? status,
    String? errorMessage,
    Map<String, dynamic>? loginData,
    String? waCode,
  }) {
    return AuthState(
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      loginData: loginData ?? this.loginData,
      waCode: waCode ?? this.waCode,
    );
  }

  bool get isLoading => status == AuthStatus.loading;
  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get hasError => status == AuthStatus.error;
}

/// Provider for AuthState
final authStateProvider = StateProvider<AuthState>((ref) {
  return const AuthState();
});
