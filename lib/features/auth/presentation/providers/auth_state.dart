import '../../domain/entities/user.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

class AuthState {
  final AuthStatus status;
  final User? user;
  final String? errorMessage;

  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
  });

  const AuthState.initial()
      : status = AuthStatus.initial,
        user = null,
        errorMessage = null;

  const AuthState.loading()
      : status = AuthStatus.loading,
        user = null,
        errorMessage = null;

  const AuthState.authenticated(User this.user)
      : status = AuthStatus.authenticated,
        errorMessage = null;

  const AuthState.unauthenticated({String? message})
      : status = AuthStatus.unauthenticated,
        user = null,
        errorMessage = message;

  const AuthState.error(String message)
      : status = AuthStatus.error,
        user = null,
        errorMessage = message;

  bool get isLoading => status == AuthStatus.loading;
  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get hasError => status == AuthStatus.error || errorMessage != null;
  Object? get error => errorMessage;

  T? whenOrNull<T>({
    T Function()? data,
    T Function(Object error, StackTrace? stackTrace)? error,
    T Function()? loading,
  }) {
    if (isLoading) return loading?.call();
    if (hasError && error != null) return error(errorMessage ?? 'Auth error', null);
    if (isAuthenticated) return data?.call();
    return null;
  }
}
