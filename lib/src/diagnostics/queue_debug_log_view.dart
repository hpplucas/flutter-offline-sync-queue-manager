import 'package:flutter/widgets.dart';

import '../models/queue_item.dart';
import '../ports/queue_storage.dart';

/// Minimal diagnostics view listing the light queue items.
///
/// Each row shows the endpoint, method and enqueue timestamp of an item. The
/// heavy attachments are not loaded because [QueueStorage.getAllRequests]
/// returns light records only.
class QueueDebugLogView extends StatelessWidget {
  /// Creates a debug log view backed by [storage].
  const QueueDebugLogView({super.key, required this.storage});

  /// The queue storage used to list the light items.
  final QueueStorage storage;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<QueueItem>>(
      future: storage.getAllRequests(),
      builder: (BuildContext context, AsyncSnapshot<List<QueueItem>> snapshot) {
        final List<QueueItem> items = snapshot.data ?? const <QueueItem>[];
        return ListView.builder(
          itemCount: items.length,
          itemBuilder: (BuildContext context, int index) {
            final QueueItem item = items[index];
            return Padding(
              padding: const EdgeInsets.all(8),
              child: Text('${item.endpoint}\n${item.method} ${item.timestamp}'),
            );
          },
        );
      },
    );
  }
}
