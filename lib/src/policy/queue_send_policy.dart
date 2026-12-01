import 'dart:async';

import '../errors/queue_exceptions.dart';
import '../ports/queue_http_transport.dart';
import 'queue_config.dart';
import 'queue_send_result.dart';

/// Whether [failure] represents an offline failure (network drop or timeout).
///
/// Any other failure is considered permanent.
bool isOfflineQueueFailure(Object failure) {
  return failure is NetworkErrorException || failure is TimeoutException;
}

/// Classifies queue item attempts into a [QueueSendResult].
class QueueSendPolicy {
  /// Creates a send policy using [config].
  const QueueSendPolicy({this.config = const QueueConfig()});

  /// The configuration used to interpret conflict statuses.
  final QueueConfig config;

  /// Classifies a transport [response] into a send result.
  QueueSendResult classify(QueueHttpResponse response) {
    final int? statusCode = response.statusCode;
    if (statusCode == null) {
      return QueueSendResult.retainAndStop;
    }
    if (response.isSuccess) {
      return QueueSendResult.success;
    }
    if (statusCode == config.conflictStatusCode || statusCode == 401) {
      return QueueSendResult.retainAndStop;
    }
    return QueueSendResult.removeAndContinue;
  }

  /// Classifies a thrown [failure] into a send result.
  QueueSendResult classifyFailure(Object failure) {
    return isOfflineQueueFailure(failure)
        ? QueueSendResult.retainAndStop
        : QueueSendResult.removeAndContinue;
  }
}
