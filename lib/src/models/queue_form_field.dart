import 'queue_attachment.dart';

/// A single field of a multipart form stored in the queue.
class QueueFormField {
  /// Creates a form field with a [name] and either a textual [value] or a list
  /// of [files], or both.
  const QueueFormField({
    required this.name,
    this.value,
    this.files,
  });

  /// Reconstructs a form field from its JSON representation.
  factory QueueFormField.fromJson(Map<String, dynamic> json) {
    final rawFiles = json['files'];
    return QueueFormField(
      name: json['name'] as String? ?? '',
      value: json['value'] as String?,
      files: rawFiles is List
          ? rawFiles
              .map((dynamic file) => QueueAttachment.fromJson(
                    (file as Map).cast<String, dynamic>(),
                  ))
              .toList()
          : null,
    );
  }

  /// The field name.
  final String name;

  /// The textual value of the field, when present.
  final String? value;

  /// The files attached to the field, when present.
  final List<QueueAttachment>? files;

  /// Creates a copy of this field, replacing the provided attributes.
  QueueFormField copyWith({
    String? name,
    String? value,
    List<QueueAttachment>? files,
  }) {
    return QueueFormField(
      name: name ?? this.name,
      value: value ?? this.value,
      files: files ?? this.files,
    );
  }

  /// Serializes this field to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      if (value != null) 'value': value,
      if (files != null)
        'files': files!.map((QueueAttachment file) => file.toJson()).toList(),
    };
  }
}
