import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/models/queue_attachment.dart';
import 'package:offline_sync_queue/src/models/queue_form_field.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';

void main() {
  group('QueueItem.isFormData', () {
    QueueItem build({List<QueueFormField>? formData}) {
      return QueueItem(
        id: 'id-1',
        method: 'POST',
        endpoint: 'https://example.com/items',
        timestamp: 1,
        formData: formData,
      );
    }

    test('is false when formData is null', () {
      expect(build().isFormData, isFalse);
    });

    test('is false when formData is empty', () {
      expect(build(formData: <QueueFormField>[]).isFormData, isFalse);
    });

    test('is true when formData has fields', () {
      expect(
        build(formData: const <QueueFormField>[
          QueueFormField(name: 'title', value: 'Hello'),
        ]).isFormData,
        isTrue,
      );
    });
  });

  group('QueueItem serialization', () {
    test('full round-trip preserves every attribute', () {
      const attachment = QueueAttachment(
        fileName: 'image.png',
        fileType: 'image/png',
        base64Data: 'aW1n',
      );
      const field = QueueFormField(
        name: 'images',
        files: <QueueAttachment>[attachment],
      );
      final item = QueueItem(
        id: 'item-1',
        method: 'PATCH',
        endpoint: 'https://example.com/items/1?expand=true',
        body: <String, dynamic>{'name': 'John', 'age': 30},
        formData: const <QueueFormField>[field],
        timestamp: 1700000000000,
        msgAlertError: 'Send failed',
        msgAlertContent: 'Please try again later',
        sendOnlyInWifi: true,
        idempotencyHeaderId: 'key-1',
      );

      final decoded =
          jsonDecode(jsonEncode(item.toJson())) as Map<String, dynamic>;
      final restored = QueueItem.fromJson(decoded);

      expect(restored.id, item.id);
      expect(restored.method, item.method);
      expect(restored.endpoint, item.endpoint);
      expect(restored.body, equals(item.body));
      expect(restored.timestamp, item.timestamp);
      expect(restored.msgAlertError, item.msgAlertError);
      expect(restored.msgAlertContent, item.msgAlertContent);
      expect(restored.sendOnlyInWifi, isTrue);
      expect(restored.idempotencyHeaderId, 'key-1');
      expect(restored.formData, hasLength(1));
      expect(restored.formData!.single.name, 'images');
      expect(restored.formData!.single.files!.single, attachment);
    });

    test('legacy record without idempotencyHeaderId yields null', () {
      final restored = QueueItem.fromJson(<String, dynamic>{
        'id': 'legacy-1',
        'method': 'POST',
        'endpoint': 'https://example.com/items',
        'timestamp': 1,
      });

      expect(restored.idempotencyHeaderId, isNull);
      expect(restored.idempotencyHeaderId, isNot(isA<bool>()));
    });

    test('invalid non-text idempotencyHeaderId yields null', () {
      final restored = QueueItem.fromJson(<String, dynamic>{
        'id': 'legacy-2',
        'method': 'POST',
        'endpoint': 'https://example.com/items',
        'timestamp': 1,
        'idempotencyHeaderId': false,
      });

      expect(restored.idempotencyHeaderId, isNull);
    });
  });
}
