// models/sync_models.dart
class SyncResult {
  final int total;
  final int successful;
  final int failed;
  final List<SyncError> errors;

  SyncResult({
    required this.total,
    required this.successful,
    required this.failed,
    required this.errors,
  });

  factory SyncResult.empty() =>
      SyncResult(total: 0, successful: 0, failed: 0, errors: []);

  bool get hasErrors => errors.isNotEmpty;
  bool get isEmpty => total == 0;
  bool get isSuccess => failed == 0 && !isEmpty;
}

class SyncError {
  final int recordId;
  final String message;
  final DateTime timestamp;

  SyncError(this.recordId, this.message) : timestamp = DateTime.now();

  @override
  String toString() => 'ID $recordId: $message';
}
