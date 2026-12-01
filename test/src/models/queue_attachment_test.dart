import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/models/queue_attachment.dart';

void main() {
  group('QueueAttachment', () {
    test('round-trip preserves file name, type and content', () {
      const attachment = QueueAttachment(
        fileName: 'photo.png',
        fileType: 'image/png',
        base64Data: 'aGVsbG8gd29ybGQ=',
      );

      final decoded =
          jsonDecode(jsonEncode(attachment.toJson())) as Map<String, dynamic>;
      final restored = QueueAttachment.fromJson(decoded);

      expect(restored.fileName, 'photo.png');
      expect(restored.fileType, 'image/png');
      expect(restored.base64Data, 'aGVsbG8gd29ybGQ=');
      expect(restored, attachment);
    });
  });
}
