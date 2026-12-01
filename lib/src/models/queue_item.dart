import 'queue_form_field.dart';

/// A request persisted in the offline queue.
class QueueItem {
  /// Creates a queued request.
  const QueueItem({
    required this.id,
    required this.method,
    required this.endpoint,
    required this.timestamp,
    this.body,
    this.formData,
    this.msgAlertError,
    this.msgAlertContent,
    this.sendOnlyInWifi = false,
    this.idempotencyHeaderId,
  });

  /// Reconstructs a queued request from its JSON representation.
  ///
  /// The [idempotencyHeaderId] is always decoded as a `String?`; a missing or
  /// non-text value becomes `null` instead of a boolean.
  factory QueueItem.fromJson(Map<String, dynamic> json) {
    final rawFormData = json['formData'];
    final rawIdempotencyHeaderId = json['idempotencyHeaderId'];
    return QueueItem(
      id: json['id'] as String? ?? '',
      method: json['method'] as String? ?? '',
      endpoint: json['endpoint'] as String? ?? '',
      body: json['body'],
      formData: rawFormData is List
          ? rawFormData
              .map((dynamic field) => QueueFormField.fromJson(
                    (field as Map).cast<String, dynamic>(),
                  ))
              .toList()
          : null,
      timestamp: _readTimestamp(json['timestamp']),
      msgAlertError: json['msgAlertError'] as String?,
      msgAlertContent: json['msgAlertContent'] as String?,
      sendOnlyInWifi: json['sendOnlyInWifi'] as bool? ?? false,
      idempotencyHeaderId:
          rawIdempotencyHeaderId is String ? rawIdempotencyHeaderId : null,
    );
  }

  /// The unique identifier of the item, also the storage key.
  final String id;

  /// The HTTP method of the request.
  final String method;

  /// The full URL, with query parameters already merged.
  final String endpoint;

  /// The raw JSON body, when the request is not multipart.
  final dynamic body;

  /// The multipart fields, when the request is a `FormData`.
  final List<QueueFormField>? formData;

  /// The enqueue instant, in milliseconds since epoch. FIFO ordering key.
  final int timestamp;

  /// The custom alert title used on permanent failure.
  final String? msgAlertError;

  /// The custom alert content used on permanent failure.
  final String? msgAlertContent;

  /// Whether the item may only be sent on Wi-Fi.
  final bool sendOnlyInWifi;

  /// The idempotency key currently associated with the item.
  final String? idempotencyHeaderId;

  /// Whether the request carries multipart form data.
  bool get isFormData => formData != null && formData!.isNotEmpty;

  /// Creates a copy of this item, replacing the provided attributes.
  QueueItem copyWith({
    String? id,
    String? method,
    String? endpoint,
    dynamic body,
    List<QueueFormField>? formData,
    int? timestamp,
    String? msgAlertError,
    String? msgAlertContent,
    bool? sendOnlyInWifi,
    String? idempotencyHeaderId,
  }) {
    return QueueItem(
      id: id ?? this.id,
      method: method ?? this.method,
      endpoint: endpoint ?? this.endpoint,
      body: body ?? this.body,
      formData: formData ?? this.formData,
      timestamp: timestamp ?? this.timestamp,
      msgAlertError: msgAlertError ?? this.msgAlertError,
      msgAlertContent: msgAlertContent ?? this.msgAlertContent,
      sendOnlyInWifi: sendOnlyInWifi ?? this.sendOnlyInWifi,
      idempotencyHeaderId: idempotencyHeaderId ?? this.idempotencyHeaderId,
    );
  }

  /// Serializes this item to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'method': method,
      'endpoint': endpoint,
      'body': body,
      'formData': formData
              ?.map((QueueFormField field) => field.toJson())
              .toList() ??
          <dynamic>[],
      'timestamp': timestamp,
      'msgAlertError': msgAlertError,
      'msgAlertContent': msgAlertContent,
      'sendOnlyInWifi': sendOnlyInWifi,
      'idempotencyHeaderId': idempotencyHeaderId,
    };
  }

  static int _readTimestamp(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }
}
