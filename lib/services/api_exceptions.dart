/// Excepción base para todos los errores relacionados con la API.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() {
    if (statusCode != null) {
      return 'Error $statusCode: $message';
    }
    return message;
  }
}

/// Lanzada cuando no hay conexión a internet.
class NetworkException extends ApiException {
  NetworkException() : super('Sin conexión a internet.');
}

/// Lanzada para errores de autenticación (ej. 401 Unauthorized).
class UnauthorizedException extends ApiException {
  UnauthorizedException([String message = 'Credenciales incorrectas o token inválido.']) 
      : super(message, statusCode: 401);
}