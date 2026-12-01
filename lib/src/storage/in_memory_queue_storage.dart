import '../models/queue_form_field.dart';
import '../models/queue_item.dart';
import '../ports/queue_storage.dart';

/// In-memory [QueueStorage] reference adapter.
///
/// Light records (without attachments) and attachments are stored separately,
/// mirroring the two-box layout of the original implementation without exposing
/// it through the contract.
class InMemoryQueueStorage implements QueueStorage {
  final Map<String, QueueItem> _lightRecords = <String, QueueItem>{};
  final Map<String, List<QueueFormField>> _blobs =
      <String, List<QueueFormField>>{};

  @override
  Future<void> upsert(String id, QueueItem item) async {
    _write(id, item);
  }

  @override
  Future<List<QueueItem>> getAllRequests() async {
    final List<QueueItem> items = _lightRecords.values.toList()
      ..sort((QueueItem a, QueueItem b) => a.timestamp.compareTo(b.timestamp));
    return List<QueueItem>.unmodifiable(items);
  }

  @override
  Future<QueueItem?> getById(String id) async {
    final QueueItem? light = _lightRecords[id];
    if (light == null) {
      return null;
    }
    return _withAttachments(light, _blobs[id]);
  }

  @override
  Future<void> update(String id, QueueItem item) async {
    _write(id, item);
  }

  @override
  Future<void> remove(String id) async {
    _blobs.remove(id);
    _lightRecords.remove(id);
  }

  @override
  Future<bool> hasPendingRequests() async {
    return _lightRecords.isNotEmpty;
  }

  @override
  Future<bool> hasNoWifiOnlyPendingRequests() async {
    return _lightRecords.values.any((QueueItem item) => !item.sendOnlyInWifi);
  }

  void _write(String id, QueueItem item) {
    _lightRecords[id] = _withoutAttachments(item);
    final List<QueueFormField>? formData = item.formData;
    if (formData == null || formData.isEmpty) {
      _blobs.remove(id);
      return;
    }
    _blobs[id] = List<QueueFormField>.unmodifiable(formData);
  }

  QueueItem _withoutAttachments(QueueItem item) {
    return QueueItem(
      id: item.id,
      method: item.method,
      endpoint: item.endpoint,
      body: item.body,
      timestamp: item.timestamp,
      msgAlertError: item.msgAlertError,
      msgAlertContent: item.msgAlertContent,
      sendOnlyInWifi: item.sendOnlyInWifi,
      idempotencyHeaderId: item.idempotencyHeaderId,
    );
  }

  QueueItem _withAttachments(QueueItem light, List<QueueFormField>? formData) {
    return QueueItem(
      id: light.id,
      method: light.method,
      endpoint: light.endpoint,
      body: light.body,
      formData: formData,
      timestamp: light.timestamp,
      msgAlertError: light.msgAlertError,
      msgAlertContent: light.msgAlertContent,
      sendOnlyInWifi: light.sendOnlyInWifi,
      idempotencyHeaderId: light.idempotencyHeaderId,
    );
  }
}
