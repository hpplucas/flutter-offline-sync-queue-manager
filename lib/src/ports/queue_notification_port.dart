/// Emits local notifications to the user.
abstract class QueueNotificationPort {
  /// Emits a failure notification with an optional [title] and [message].
  Future<void> notifyFailure({String? title, String? message});
}
