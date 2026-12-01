/// Offline sync queue package.
///
/// Domain-agnostic offline request queue with FIFO ordering, idempotency,
/// Wi-Fi-only items and pluggable ports for storage, transport, connectivity,
/// diagnostics and user-facing notifications.
library;

export 'src/connectivity/in_memory_connectivity_monitor.dart';
export 'src/connectivity/offline_state.dart';
export 'src/diagnostics/queue_debug_log_view.dart';
export 'src/errors/queue_exceptions.dart';
export 'src/http/queued_request_client.dart';
export 'src/http/queued_request_result.dart';
export 'src/http/url_query.dart';
export 'src/merge/offline_merge_helper.dart';
export 'src/models/queue_attachment.dart';
export 'src/models/queue_form_field.dart';
export 'src/models/queue_item.dart';
export 'src/models/queue_linked_entity.dart';
export 'src/policy/queue_config.dart';
export 'src/policy/queue_send_policy.dart';
export 'src/policy/queue_send_result.dart';
export 'src/ports/connectivity_monitor.dart';
export 'src/ports/queue_alert_port.dart';
export 'src/ports/queue_auth_hook.dart';
export 'src/ports/queue_clock.dart';
export 'src/ports/queue_http_transport.dart';
export 'src/ports/queue_id_generator.dart';
export 'src/ports/queue_notification_port.dart';
export 'src/ports/queue_storage.dart';
export 'src/services/offline_queue_manager.dart';
export 'src/storage/in_memory_queue_storage.dart';
