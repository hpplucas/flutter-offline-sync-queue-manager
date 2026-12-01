/// Base exception for all queue-related failures.
class QueueException implements Exception {
  /// Creates a queue exception with a human-readable [message] and an optional
  /// underlying [cause].
  const QueueException(this.message, [this.cause]);

  /// The human-readable failure description.
  final String message;

  /// The underlying error, when applicable.
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when a request could not reach the server due to a network failure.
///
/// Network drops and timeouts are reported through this exception.
class NetworkErrorException extends QueueException {
  /// Creates a network failure exception.
  const NetworkErrorException(super.message, [super.cause]);
}

/// Thrown when an item requires Wi-Fi but no Wi-Fi connection is available.
class NoWifiException extends QueueException {
  /// Creates a Wi-Fi unavailability exception.
  const NoWifiException(super.message, [super.cause]);
}
