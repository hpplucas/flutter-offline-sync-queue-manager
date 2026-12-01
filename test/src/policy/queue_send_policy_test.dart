import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/errors/queue_exceptions.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/policy/queue_config.dart';
import 'package:offline_sync_queue/src/policy/queue_send_policy.dart';
import 'package:offline_sync_queue/src/policy/queue_send_result.dart';

void main() {
  const QueueSendPolicy policy = QueueSendPolicy();

  group('QueueSendPolicy.classify', () {
    test('successful status removes the item and continues', () {
      expect(
        policy.classify(const QueueHttpResponse(statusCode: 200)),
        QueueSendResult.success,
      );
    });

    test('successful 2xx range removes the item and continues', () {
      expect(
        policy.classify(const QueueHttpResponse(statusCode: 204)),
        QueueSendResult.success,
      );
    });

    test('null status retains the item and stops', () {
      expect(
        policy.classify(const QueueHttpResponse()),
        QueueSendResult.retainAndStop,
      );
    });

    test('conflict status retains the item and stops', () {
      expect(
        policy.classify(const QueueHttpResponse(statusCode: 409)),
        QueueSendResult.retainAndStop,
      );
    });

    test('unauthorized status retains the item and stops', () {
      expect(
        policy.classify(const QueueHttpResponse(statusCode: 401)),
        QueueSendResult.retainAndStop,
      );
    });

    test('other error status removes the item and continues', () {
      expect(
        policy.classify(const QueueHttpResponse(statusCode: 400)),
        QueueSendResult.removeAndContinue,
      );
      expect(
        policy.classify(const QueueHttpResponse(statusCode: 500)),
        QueueSendResult.removeAndContinue,
      );
    });

    test('uses the configured conflict status', () {
      const QueueSendPolicy custom = QueueSendPolicy(
        config: QueueConfig(conflictStatusCode: 422),
      );

      expect(
        custom.classify(const QueueHttpResponse(statusCode: 422)),
        QueueSendResult.retainAndStop,
      );
      expect(
        custom.classify(const QueueHttpResponse(statusCode: 409)),
        QueueSendResult.removeAndContinue,
      );
    });
  });

  group('offline failure classification', () {
    test('network errors are classified as offline', () {
      const NetworkErrorException failure = NetworkErrorException('offline');

      expect(isOfflineQueueFailure(failure), isTrue);
      expect(policy.classifyFailure(failure), QueueSendResult.retainAndStop);
    });

    test('timeouts are classified as offline', () {
      final TimeoutException failure = TimeoutException('timeout');

      expect(isOfflineQueueFailure(failure), isTrue);
      expect(policy.classifyFailure(failure), QueueSendResult.retainAndStop);
    });

    test('other failures are classified as permanent', () {
      final StateError failure = StateError('unexpected');

      expect(isOfflineQueueFailure(failure), isFalse);
      expect(
        policy.classifyFailure(failure),
        QueueSendResult.removeAndContinue,
      );
    });
  });
}
