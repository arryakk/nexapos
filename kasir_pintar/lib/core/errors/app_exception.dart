class AppException implements Exception {
  final String message;
  final String? code;
  final Object? cause;

  const AppException(this.message, {this.code, this.cause});

  @override
  String toString() => message;
}

class AuthFailureException extends AppException {
  const AuthFailureException(super.message, {super.code, super.cause});
}

class NetworkOfflineException extends AppException {
  const NetworkOfflineException([
    super.message = 'Tidak ada koneksi internet. Periksa jaringan Anda.',
  ]);
}

class PermissionDeniedException extends AppException {
  const PermissionDeniedException([
    super.message = 'Anda tidak memiliki izin untuk melakukan tindakan ini.',
  ]);
}
