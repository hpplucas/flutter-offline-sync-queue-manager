/// A file attached to a queued form field, serialized as base64.
class QueueAttachment {
  /// Creates an attachment with the given [fileName], [fileType] (MIME type)
  /// and [base64Data] content.
  const QueueAttachment({
    required this.fileName,
    required this.fileType,
    required this.base64Data,
  });

  /// Reconstructs an attachment from its JSON representation.
  factory QueueAttachment.fromJson(Map<String, dynamic> json) {
    return QueueAttachment(
      fileName: json['fileName'] as String? ?? '',
      fileType: json['fileType'] as String? ?? 'application/octet-stream',
      base64Data: json['base64Data'] as String? ?? '',
    );
  }

  /// The original file name.
  final String fileName;

  /// The MIME type of the file content.
  final String fileType;

  /// The file content encoded as base64.
  final String base64Data;

  /// Serializes this attachment to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'fileName': fileName,
      'fileType': fileType,
      'base64Data': base64Data,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is QueueAttachment &&
        other.fileName == fileName &&
        other.fileType == fileType &&
        other.base64Data == base64Data;
  }

  @override
  int get hashCode => Object.hash(fileName, fileType, base64Data);
}
