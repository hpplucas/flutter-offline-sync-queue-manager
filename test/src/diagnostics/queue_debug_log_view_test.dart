import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/diagnostics/queue_debug_log_view.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

QueueItem buildItem({
  required String id,
  required String method,
  required String endpoint,
  required int timestamp,
}) {
  return QueueItem(
    id: id,
    method: method,
    endpoint: endpoint,
    timestamp: timestamp,
  );
}

Widget wrap(QueueDebugLogView view) {
  return Directionality(textDirection: TextDirection.ltr, child: view);
}

void main() {
  testWidgets(
    'lists the light queue items with endpoint, method and timestamp',
    (WidgetTester tester) async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      await storage.upsert(
        'first',
        buildItem(
          id: 'first',
          method: 'POST',
          endpoint: 'https://example.com/first',
          timestamp: 10,
        ),
      );
      await storage.upsert(
        'second',
        buildItem(
          id: 'second',
          method: 'GET',
          endpoint: 'https://example.com/second',
          timestamp: 20,
        ),
      );

      await tester.pumpWidget(wrap(QueueDebugLogView(storage: storage)));
      await tester.pumpAndSettle();

      expect(find.textContaining('https://example.com/first'), findsOneWidget);
      expect(find.textContaining('POST 10'), findsOneWidget);
      expect(find.textContaining('https://example.com/second'), findsOneWidget);
      expect(find.textContaining('GET 20'), findsOneWidget);
    },
  );

  testWidgets('renders an empty list when the queue has no items', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      wrap(QueueDebugLogView(storage: InMemoryQueueStorage())),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Text), findsNothing);
  });
}
