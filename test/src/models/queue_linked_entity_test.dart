import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/models/queue_linked_entity.dart';

class _MinimalEntity extends QueueLinkedEntity {
  const _MinimalEntity({super.queueId, required this.name});

  factory _MinimalEntity.fromJson(Map<String, dynamic> json) {
    return _MinimalEntity(
      queueId: json['queueId'] as String?,
      name: json['name'] as String? ?? '',
    );
  }

  final String name;

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{'queueId': queueId, 'name': name};
  }

  @override
  _MinimalEntity withQueueId(String? queueId) {
    return _MinimalEntity(queueId: queueId, name: name);
  }
}

void main() {
  group('QueueLinkedEntity', () {
    test('minimal entity implements the contract and deserializes', () {
      final entity = QueueLinkedEntity.fromJson(
        <String, dynamic>{'queueId': 'queue-1', 'name': 'Example'},
        _MinimalEntity.fromJson,
      );

      expect(entity, isA<_MinimalEntity>());
      expect(entity.queueId, 'queue-1');
      expect(entity.name, 'Example');
      expect(entity.toJson(), <String, dynamic>{
        'queueId': 'queue-1',
        'name': 'Example',
      });
    });

    test('queue identifier is optional', () {
      final entity = _MinimalEntity.fromJson(<String, dynamic>{'name': 'Bare'});

      expect(entity.queueId, isNull);
      expect(entity.withQueueId('queue-2').queueId, 'queue-2');
    });
  });
}
