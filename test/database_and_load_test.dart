import 'dart:convert';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:u_and_me/database/app_database.dart';
import 'package:u_and_me/services/mochi_prompt_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Drift SQLite AppDatabase Functional & Load Tests', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('inserts, replaces, and streams Mochi chat messages accurately', () async {
      final streamCounts = <int>[];
      final sub = db.watchMochiMessageCount().listen(streamCounts.add);

      await db.replaceMochiMessages([
        MochiMessagesTableCompanion.insert(
          sessionId: const Value('sess-1'),
          message: 'hey mochi',
          isUser: true,
        ),
        MochiMessagesTableCompanion.insert(
          sessionId: const Value('sess-1'),
          message: 'hii bestie!!',
          isUser: false,
        ),
      ]);

      final rows = await db.getAllMochiMessages();
      expect(rows.length, 2);
      expect(rows[0].message, 'hey mochi');
      expect(rows[1].isUser, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(streamCounts, contains(2));
      await sub.cancel();
    });

    test('LOAD TEST: bulk writes and reads 2,000 Mochi messages under 2 seconds', () async {
      final sw = Stopwatch()..start();
      final entries = List.generate(
        2000,
        (i) => MochiMessagesTableCompanion.insert(
          sessionId: Value('sess-${i % 20}'),
          message: 'Message payload #$i for stress testing SQLite throughput',
          isUser: i.isEven,
          timeLabel: const Value('12:00'),
        ),
      );

      await db.replaceMochiMessages(entries);
      final fetched = await db.getAllMochiMessages();
      sw.stop();

      expect(fetched.length, 2000);
      expect(fetched.first.message, startsWith('Message payload #0'));
      expect(fetched.last.message, startsWith('Message payload #1999'));
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });

    test('LOAD TEST: 500 concurrent offline queue writes and batch cleanup', () async {
      final sw = Stopwatch()..start();
      final futures = List.generate(500, (i) {
        return db.insertOfflineAction(
          OfflineSyncActionsTableCompanion.insert(
            id: 'action-$i',
            actionType: i % 2 == 0 ? 'log_mood' : 'clock_in',
            payloadJson: jsonEncode({'index': i, 'score': (i % 5) + 1}),
            timestamp: DateTime(2026, 12, 29, 12, 0, 0)
                .add(Duration(seconds: i))
                .toIso8601String(),
          ),
        );
      });

      await Future.wait(futures);
      final queue = await db.getOfflineQueue();
      expect(queue.length, 500);

      await db.removeOfflineActionsByIds(queue.map((e) => e.id).toList());
      final afterDelete = await db.getOfflineQueue();
      sw.stop();

      expect(afterDelete, isEmpty);
      expect(sw.elapsedMilliseconds, lessThan(3000));
    });

    test('clearAllUserData wipes both Mochi messages and offline sync queue on logout', () async {
      await db.replaceMochiMessages([
        MochiMessagesTableCompanion.insert(
          sessionId: const Value('sess-user-a'),
          message: 'private user A message',
          isUser: true,
        ),
      ]);
      await db.insertOfflineAction(
        OfflineSyncActionsTableCompanion.insert(
          id: 'offline-user-a',
          actionType: 'log_mood',
          payloadJson: '{"score":4}',
          timestamp: '2026-12-29T12:00:00Z',
        ),
      );

      expect((await db.getAllMochiMessages()).length, 1);
      expect((await db.getOfflineQueue()).length, 1);

      await db.clearAllUserData();

      expect(await db.getAllMochiMessages(), isEmpty);
      expect(await db.getOfflineQueue(), isEmpty);
    });
  });

  group('UUID Matching & Service Throughput Load Tests', () {
    test('LOAD TEST: UUID-first direct message filtering isolates duplicate names across 5,000 messages', () {
      const targetPartnerId = 'uuid-alex-2';
      const targetCleanName = 'alex';

      final messages = List.generate(5000, (i) {
        final isTarget = i % 5 == 0;
        return {
          'sender_id': isTarget ? targetPartnerId : 'uuid-alex-1',
          'receiver_id': 'uuid-me',
          'sender_name': 'Alex',
          'receiver_name': 'Me',
          'message': 'msg-$i',
        };
      });

      final sw = Stopwatch()..start();
      final filtered = messages.where((m) {
        final senderId = m['sender_id']?.toString().trim();
        final receiverId = m['receiver_id']?.toString().trim();
        if (targetPartnerId.isNotEmpty &&
            ((senderId != null && senderId.isNotEmpty) ||
                (receiverId != null && receiverId.isNotEmpty))) {
          return senderId == targetPartnerId || receiverId == targetPartnerId;
        }
        final sender = (m['sender_name'] ?? '').trim().toLowerCase();
        final receiver = (m['receiver_name'] ?? '').trim().toLowerCase();
        return sender == targetCleanName || receiver == targetCleanName;
      }).toList();
      sw.stop();

      expect(filtered.length, 1000);
      expect(filtered.every((m) => m['sender_id'] == targetPartnerId), isTrue);
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test('LOAD TEST: 1,000 cognitive distortion + sentence completion evaluations', () {
      final sw = Stopwatch()..start();
      for (int i = 0; i < 1000; i++) {
        final distortions = MochiPromptService.instance.detectCognitiveDistortions(
          'I always mess up and everyone thinks I am a total failure #$i',
        );
        expect(distortions, isNotEmpty);
        final completed = MochiPromptService.instance.ensureCompleteSentence(
          'Hey take a breath #$i',
        );
        expect(completed, endsWith('.'));
      }
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(500));
    });
  });
}
