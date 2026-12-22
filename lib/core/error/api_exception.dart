class ApiException implements Exception {
  ApiException(this.message, {this.status = 400, this.code});

  final String message;
  final int status;
  final String? code;

  @override
  String toString() => message;
}

class SessionExpiredException extends ApiException {
  SessionExpiredException()
    : super('Your session has expired. Sign in again.', status: 401);
}
