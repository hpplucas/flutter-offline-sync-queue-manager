import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/models/queue_attachment.dart';
import 'package:offline_sync_queue/src/models/queue_form_field.dart';

void main() {
  group('QueueFormField', () {
    test('serializes a textual field without attachments', () {
      const field = QueueFormField(name: 'title', value: 'Hello');

      final decoded =
          jsonDecode(jsonEncode(field.toJson())) as Map<String, dynamic>;
      final restored = QueueFormField.fromJson(decoded);

      expect(restored.name, 'title');
      expect(restored.value, 'Hello');
      expect(restored.files, isNull);
      expect(field.toJson().containsKey('files'), isFalse);
    });

    test('serializes a field with attachments', () {
      const attachment = QueueAttachment(
        fileName: 'doc.pdf',
        fileType: 'application/pdf',
        base64Data: 'cGRm',
      );
      const field = QueueFormField(
        name: 'documents',
        files: <QueueAttachment>[attachment],
      );

      final decoded =
          jsonDecode(jsonEncode(field.toJson())) as Map<String, dynamic>;
      final restored = QueueFormField.fromJson(decoded);

      expect(restored.name, 'documents');
      expect(restored.value, isNull);
      expect(restored.files, isNotNull);
      expect(restored.files, hasLength(1));
      expect(restored.files!.single, attachment);
    });

    test('copyWith replaces only the provided attributes', () {
      const field = QueueFormField(name: 'name', value: 'old');

      final updated = field.copyWith(value: 'new');

      expect(updated.name, 'name');
      expect(updated.value, 'new');
    });
  });
}
