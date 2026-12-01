/// Displays alerts to the user.
abstract class QueueAlertPort {
  /// Displays an alert with an optional [title] and [content].
  Future<void> showAlert({String? title, String? content});
}
