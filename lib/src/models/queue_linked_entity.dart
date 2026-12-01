/// Builds a concrete [QueueLinkedEntity] from its JSON representation.
typedef QueueLinkedEntityFactory<T extends QueueLinkedEntity> = T Function(
  Map<String, dynamic> json,
);

/// A domain-agnostic contract for entities that can be linked to a queue item.
///
/// The package never knows the concrete entity type; consumers implement this
/// contract and provide their own deserialization factory.
abstract class QueueLinkedEntity {
  /// Creates an entity carrying an optional [queueId].
  const QueueLinkedEntity({this.queueId});

  /// Deserializes a concrete entity using the provided [factory].
  static T fromJson<T extends QueueLinkedEntity>(
    Map<String, dynamic> json,
    QueueLinkedEntityFactory<T> factory,
  ) {
    return factory(json);
  }

  /// The identifier of the queue item linked to this entity, when present.
  final String? queueId;

  /// Serializes this entity to a JSON-compatible map.
  Map<String, dynamic> toJson();

  /// Creates a copy of this entity linked to the given [queueId].
  QueueLinkedEntity withQueueId(String? queueId);
}
