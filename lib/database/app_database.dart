import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class MochiMessagesTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sessionId => text().nullable()();
  TextColumn get message => text()();
  BoolColumn get isUser => boolean()();
  TextColumn get actionType => text().nullable()();
  TextColumn get timeLabel => text().withDefault(const Constant('Now'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class OfflineSyncActionsTable extends Table {
  TextColumn get id => text()();
  TextColumn get actionType => text()();
  TextColumn get payloadJson => text()();
  TextColumn get timestamp => text()();

  @override
  Set<Column> get primaryKey => {id};
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(
      '${dbFolder.path}${Platform.pathSeparator}u_and_me_local.sqlite',
    );
    return NativeDatabase.createInBackground(file);
  });
}

@DriftDatabase(tables: [MochiMessagesTable, OfflineSyncActionsTable])
class AppDatabase extends _$AppDatabase {
  AppDatabase._() : super(_openConnection());
  static final AppDatabase instance = AppDatabase._();

  @visibleForTesting
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  // ── Mochi Local Chat Messages ────────────────────────────────────────────
  Future<List<MochiMessagesTableData>> getAllMochiMessages() {
    return (select(mochiMessagesTable)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  Stream<int> watchMochiMessageCount() {
    return select(mochiMessagesTable).watch().map((rows) => rows.length);
  }

  Future<void> replaceMochiMessages(
    List<MochiMessagesTableCompanion> entries,
  ) async {
    await transaction(() async {
      await delete(mochiMessagesTable).go();
      if (entries.isNotEmpty) {
        await batch((b) {
          b.insertAll(mochiMessagesTable, entries);
        });
      }
    });
  }

  // ── Offline Sync Queue ───────────────────────────────────────────────────
  Future<List<OfflineSyncActionsTableData>> getOfflineQueue() {
    return (select(offlineSyncActionsTable)
          ..orderBy([(t) => OrderingTerm.asc(t.timestamp)]))
        .get();
  }

  Stream<int> watchOfflineQueueCount() {
    return select(offlineSyncActionsTable).watch().map((rows) => rows.length);
  }

  Future<void> insertOfflineAction(OfflineSyncActionsTableCompanion entry) {
    return into(offlineSyncActionsTable).insertOnConflictUpdate(entry);
  }

  Future<void> removeOfflineActionsByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    await (delete(offlineSyncActionsTable)..where((t) => t.id.isIn(ids))).go();
  }

  /// Clears all user-scoped local SQLite tables on logout so a subsequent
  /// account on the same device starts completely isolated.
  Future<void> clearAllUserData() async {
    await transaction(() async {
      await delete(mochiMessagesTable).go();
      await delete(offlineSyncActionsTable).go();
    });
  }
}
