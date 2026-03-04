// models/biometric_models.dart
import 'package:local_auth/local_auth.dart';

class BiometricAvailability {
  final bool canCheck;
  final bool isSupported;
  final List<BiometricType> availableTypes;
  final bool isAvailable;
  final String? error;

  BiometricAvailability({
    required this.canCheck,
    required this.isSupported,
    required this.availableTypes,
    required this.isAvailable,
    this.error,
  });

  factory BiometricAvailability.error(String error) => BiometricAvailability(
    canCheck: false,
    isSupported: false,
    availableTypes: [],
    isAvailable: false,
    error: error,
  );
}

class BiometricAuthException implements Exception {
  final String message;
  BiometricAuthException(this.message);

  @override
  String toString() => 'BiometricAuthException: $message';
}
