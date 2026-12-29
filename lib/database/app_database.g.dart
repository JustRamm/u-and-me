// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $MochiMessagesTableTable extends MochiMessagesTable
    with TableInfo<$MochiMessagesTableTable, MochiMessagesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MochiMessagesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _messageMeta = const VerificationMeta(
    'message',
  );
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
    'message',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isUserMeta = const VerificationMeta('isUser');
  @override
  late final GeneratedColumn<bool> isUser = GeneratedColumn<bool>(
    'is_user',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_user" IN (0, 1))',
    ),
  );
  static const VerificationMeta _actionTypeMeta = const VerificationMeta(
    'actionType',
  );
  @override
  late final GeneratedColumn<String> actionType = GeneratedColumn<String>(
    'action_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeLabelMeta = const VerificationMeta(
    'timeLabel',
  );
  @override
  late final GeneratedColumn<String> timeLabel = GeneratedColumn<String>(
    'time_label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('Now'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    message,
    isUser,
    actionType,
    timeLabel,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'mochi_messages_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<MochiMessagesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    }
    if (data.containsKey('message')) {
      context.handle(
        _messageMeta,
        message.isAcceptableOrUnknown(data['message']!, _messageMeta),
      );
    } else if (isInserting) {
      context.missing(_messageMeta);
    }
    if (data.containsKey('is_user')) {
      context.handle(
        _isUserMeta,
        isUser.isAcceptableOrUnknown(data['is_user']!, _isUserMeta),
      );
    } else if (isInserting) {
      context.missing(_isUserMeta);
    }
    if (data.containsKey('action_type')) {
      context.handle(
        _actionTypeMeta,
        actionType.isAcceptableOrUnknown(data['action_type']!, _actionTypeMeta),
      );
    }
    if (data.containsKey('time_label')) {
      context.handle(
        _timeLabelMeta,
        timeLabel.isAcceptableOrUnknown(data['time_label']!, _timeLabelMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MochiMessagesTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MochiMessagesTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      ),
      message: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message'],
      )!,
      isUser: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_user'],
      )!,
      actionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action_type'],
      ),
      timeLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_label'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $MochiMessagesTableTable createAlias(String alias) {
    return $MochiMessagesTableTable(attachedDatabase, alias);
  }
}

class MochiMessagesTableData extends DataClass
    implements Insertable<MochiMessagesTableData> {
  final int id;
  final String? sessionId;
  final String message;
  final bool isUser;
  final String? actionType;
  final String timeLabel;
  final DateTime createdAt;
  const MochiMessagesTableData({
    required this.id,
    this.sessionId,
    required this.message,
    required this.isUser,
    this.actionType,
    required this.timeLabel,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || sessionId != null) {
      map['session_id'] = Variable<String>(sessionId);
    }
    map['message'] = Variable<String>(message);
    map['is_user'] = Variable<bool>(isUser);
    if (!nullToAbsent || actionType != null) {
      map['action_type'] = Variable<String>(actionType);
    }
    map['time_label'] = Variable<String>(timeLabel);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  MochiMessagesTableCompanion toCompanion(bool nullToAbsent) {
    return MochiMessagesTableCompanion(
      id: Value(id),
      sessionId: sessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionId),
      message: Value(message),
      isUser: Value(isUser),
      actionType: actionType == null && nullToAbsent
          ? const Value.absent()
          : Value(actionType),
      timeLabel: Value(timeLabel),
      createdAt: Value(createdAt),
    );
  }

  factory MochiMessagesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MochiMessagesTableData(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<String?>(json['sessionId']),
      message: serializer.fromJson<String>(json['message']),
      isUser: serializer.fromJson<bool>(json['isUser']),
      actionType: serializer.fromJson<String?>(json['actionType']),
      timeLabel: serializer.fromJson<String>(json['timeLabel']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<String?>(sessionId),
      'message': serializer.toJson<String>(message),
      'isUser': serializer.toJson<bool>(isUser),
      'actionType': serializer.toJson<String?>(actionType),
      'timeLabel': serializer.toJson<String>(timeLabel),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  MochiMessagesTableData copyWith({
    int? id,
    Value<String?> sessionId = const Value.absent(),
    String? message,
    bool? isUser,
    Value<String?> actionType = const Value.absent(),
    String? timeLabel,
    DateTime? createdAt,
  }) => MochiMessagesTableData(
    id: id ?? this.id,
    sessionId: sessionId.present ? sessionId.value : this.sessionId,
    message: message ?? this.message,
    isUser: isUser ?? this.isUser,
    actionType: actionType.present ? actionType.value : this.actionType,
    timeLabel: timeLabel ?? this.timeLabel,
    createdAt: createdAt ?? this.createdAt,
  );
  MochiMessagesTableData copyWithCompanion(MochiMessagesTableCompanion data) {
    return MochiMessagesTableData(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      message: data.message.present ? data.message.value : this.message,
      isUser: data.isUser.present ? data.isUser.value : this.isUser,
      actionType: data.actionType.present
          ? data.actionType.value
          : this.actionType,
      timeLabel: data.timeLabel.present ? data.timeLabel.value : this.timeLabel,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MochiMessagesTableData(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('message: $message, ')
          ..write('isUser: $isUser, ')
          ..write('actionType: $actionType, ')
          ..write('timeLabel: $timeLabel, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    message,
    isUser,
    actionType,
    timeLabel,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MochiMessagesTableData &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.message == this.message &&
          other.isUser == this.isUser &&
          other.actionType == this.actionType &&
          other.timeLabel == this.timeLabel &&
          other.createdAt == this.createdAt);
}

class MochiMessagesTableCompanion
    extends UpdateCompanion<MochiMessagesTableData> {
  final Value<int> id;
  final Value<String?> sessionId;
  final Value<String> message;
  final Value<bool> isUser;
  final Value<String?> actionType;
  final Value<String> timeLabel;
  final Value<DateTime> createdAt;
  const MochiMessagesTableCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.message = const Value.absent(),
    this.isUser = const Value.absent(),
    this.actionType = const Value.absent(),
    this.timeLabel = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  MochiMessagesTableCompanion.insert({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    required String message,
    required bool isUser,
    this.actionType = const Value.absent(),
    this.timeLabel = const Value.absent(),
    this.createdAt = const Value.absent(),
  }) : message = Value(message),
       isUser = Value(isUser);
  static Insertable<MochiMessagesTableData> custom({
    Expression<int>? id,
    Expression<String>? sessionId,
    Expression<String>? message,
    Expression<bool>? isUser,
    Expression<String>? actionType,
    Expression<String>? timeLabel,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (message != null) 'message': message,
      if (isUser != null) 'is_user': isUser,
      if (actionType != null) 'action_type': actionType,
      if (timeLabel != null) 'time_label': timeLabel,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  MochiMessagesTableCompanion copyWith({
    Value<int>? id,
    Value<String?>? sessionId,
    Value<String>? message,
    Value<bool>? isUser,
    Value<String?>? actionType,
    Value<String>? timeLabel,
    Value<DateTime>? createdAt,
  }) {
    return MochiMessagesTableCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      message: message ?? this.message,
      isUser: isUser ?? this.isUser,
      actionType: actionType ?? this.actionType,
      timeLabel: timeLabel ?? this.timeLabel,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    if (isUser.present) {
      map['is_user'] = Variable<bool>(isUser.value);
    }
    if (actionType.present) {
      map['action_type'] = Variable<String>(actionType.value);
    }
    if (timeLabel.present) {
      map['time_label'] = Variable<String>(timeLabel.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MochiMessagesTableCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('message: $message, ')
          ..write('isUser: $isUser, ')
          ..write('actionType: $actionType, ')
          ..write('timeLabel: $timeLabel, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $OfflineSyncActionsTableTable extends OfflineSyncActionsTable
    with TableInfo<$OfflineSyncActionsTableTable, OfflineSyncActionsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflineSyncActionsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actionTypeMeta = const VerificationMeta(
    'actionType',
  );
  @override
  late final GeneratedColumn<String> actionType = GeneratedColumn<String>(
    'action_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<String> timestamp = GeneratedColumn<String>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    actionType,
    payloadJson,
    timestamp,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_sync_actions_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<OfflineSyncActionsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('action_type')) {
      context.handle(
        _actionTypeMeta,
        actionType.isAcceptableOrUnknown(data['action_type']!, _actionTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_actionTypeMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OfflineSyncActionsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflineSyncActionsTableData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      actionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action_type'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timestamp'],
      )!,
    );
  }

  @override
  $OfflineSyncActionsTableTable createAlias(String alias) {
    return $OfflineSyncActionsTableTable(attachedDatabase, alias);
  }
}

class OfflineSyncActionsTableData extends DataClass
    implements Insertable<OfflineSyncActionsTableData> {
  final String id;
  final String actionType;
  final String payloadJson;
  final String timestamp;
  const OfflineSyncActionsTableData({
    required this.id,
    required this.actionType,
    required this.payloadJson,
    required this.timestamp,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['action_type'] = Variable<String>(actionType);
    map['payload_json'] = Variable<String>(payloadJson);
    map['timestamp'] = Variable<String>(timestamp);
    return map;
  }

  OfflineSyncActionsTableCompanion toCompanion(bool nullToAbsent) {
    return OfflineSyncActionsTableCompanion(
      id: Value(id),
      actionType: Value(actionType),
      payloadJson: Value(payloadJson),
      timestamp: Value(timestamp),
    );
  }

  factory OfflineSyncActionsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflineSyncActionsTableData(
      id: serializer.fromJson<String>(json['id']),
      actionType: serializer.fromJson<String>(json['actionType']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      timestamp: serializer.fromJson<String>(json['timestamp']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'actionType': serializer.toJson<String>(actionType),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'timestamp': serializer.toJson<String>(timestamp),
    };
  }

  OfflineSyncActionsTableData copyWith({
    String? id,
    String? actionType,
    String? payloadJson,
    String? timestamp,
  }) => OfflineSyncActionsTableData(
    id: id ?? this.id,
    actionType: actionType ?? this.actionType,
    payloadJson: payloadJson ?? this.payloadJson,
    timestamp: timestamp ?? this.timestamp,
  );
  OfflineSyncActionsTableData copyWithCompanion(
    OfflineSyncActionsTableCompanion data,
  ) {
    return OfflineSyncActionsTableData(
      id: data.id.present ? data.id.value : this.id,
      actionType: data.actionType.present
          ? data.actionType.value
          : this.actionType,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflineSyncActionsTableData(')
          ..write('id: $id, ')
          ..write('actionType: $actionType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('timestamp: $timestamp')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, actionType, payloadJson, timestamp);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflineSyncActionsTableData &&
          other.id == this.id &&
          other.actionType == this.actionType &&
          other.payloadJson == this.payloadJson &&
          other.timestamp == this.timestamp);
}

class OfflineSyncActionsTableCompanion
    extends UpdateCompanion<OfflineSyncActionsTableData> {
  final Value<String> id;
  final Value<String> actionType;
  final Value<String> payloadJson;
  final Value<String> timestamp;
  final Value<int> rowid;
  const OfflineSyncActionsTableCompanion({
    this.id = const Value.absent(),
    this.actionType = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OfflineSyncActionsTableCompanion.insert({
    required String id,
    required String actionType,
    required String payloadJson,
    required String timestamp,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       actionType = Value(actionType),
       payloadJson = Value(payloadJson),
       timestamp = Value(timestamp);
  static Insertable<OfflineSyncActionsTableData> custom({
    Expression<String>? id,
    Expression<String>? actionType,
    Expression<String>? payloadJson,
    Expression<String>? timestamp,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (actionType != null) 'action_type': actionType,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (timestamp != null) 'timestamp': timestamp,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OfflineSyncActionsTableCompanion copyWith({
    Value<String>? id,
    Value<String>? actionType,
    Value<String>? payloadJson,
    Value<String>? timestamp,
    Value<int>? rowid,
  }) {
    return OfflineSyncActionsTableCompanion(
      id: id ?? this.id,
      actionType: actionType ?? this.actionType,
      payloadJson: payloadJson ?? this.payloadJson,
      timestamp: timestamp ?? this.timestamp,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (actionType.present) {
      map['action_type'] = Variable<String>(actionType.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<String>(timestamp.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflineSyncActionsTableCompanion(')
          ..write('id: $id, ')
          ..write('actionType: $actionType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('timestamp: $timestamp, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $MochiMessagesTableTable mochiMessagesTable =
      $MochiMessagesTableTable(this);
  late final $OfflineSyncActionsTableTable offlineSyncActionsTable =
      $OfflineSyncActionsTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    mochiMessagesTable,
    offlineSyncActionsTable,
  ];
}

typedef $$MochiMessagesTableTableCreateCompanionBuilder =
    MochiMessagesTableCompanion Function({
      Value<int> id,
      Value<String?> sessionId,
      required String message,
      required bool isUser,
      Value<String?> actionType,
      Value<String> timeLabel,
      Value<DateTime> createdAt,
    });
typedef $$MochiMessagesTableTableUpdateCompanionBuilder =
    MochiMessagesTableCompanion Function({
      Value<int> id,
      Value<String?> sessionId,
      Value<String> message,
      Value<bool> isUser,
      Value<String?> actionType,
      Value<String> timeLabel,
      Value<DateTime> createdAt,
    });

class $$MochiMessagesTableTableFilterComposer
    extends Composer<_$AppDatabase, $MochiMessagesTableTable> {
  $$MochiMessagesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isUser => $composableBuilder(
    column: $table.isUser,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeLabel => $composableBuilder(
    column: $table.timeLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MochiMessagesTableTableOrderingComposer
    extends Composer<_$AppDatabase, $MochiMessagesTableTable> {
  $$MochiMessagesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isUser => $composableBuilder(
    column: $table.isUser,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeLabel => $composableBuilder(
    column: $table.timeLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MochiMessagesTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $MochiMessagesTableTable> {
  $$MochiMessagesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);

  GeneratedColumn<bool> get isUser =>
      $composableBuilder(column: $table.isUser, builder: (column) => column);

  GeneratedColumn<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeLabel =>
      $composableBuilder(column: $table.timeLabel, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$MochiMessagesTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MochiMessagesTableTable,
          MochiMessagesTableData,
          $$MochiMessagesTableTableFilterComposer,
          $$MochiMessagesTableTableOrderingComposer,
          $$MochiMessagesTableTableAnnotationComposer,
          $$MochiMessagesTableTableCreateCompanionBuilder,
          $$MochiMessagesTableTableUpdateCompanionBuilder,
          (
            MochiMessagesTableData,
            BaseReferences<
              _$AppDatabase,
              $MochiMessagesTableTable,
              MochiMessagesTableData
            >,
          ),
          MochiMessagesTableData,
          PrefetchHooks Function()
        > {
  $$MochiMessagesTableTableTableManager(
    _$AppDatabase db,
    $MochiMessagesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MochiMessagesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MochiMessagesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MochiMessagesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> sessionId = const Value.absent(),
                Value<String> message = const Value.absent(),
                Value<bool> isUser = const Value.absent(),
                Value<String?> actionType = const Value.absent(),
                Value<String> timeLabel = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => MochiMessagesTableCompanion(
                id: id,
                sessionId: sessionId,
                message: message,
                isUser: isUser,
                actionType: actionType,
                timeLabel: timeLabel,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> sessionId = const Value.absent(),
                required String message,
                required bool isUser,
                Value<String?> actionType = const Value.absent(),
                Value<String> timeLabel = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => MochiMessagesTableCompanion.insert(
                id: id,
                sessionId: sessionId,
                message: message,
                isUser: isUser,
                actionType: actionType,
                timeLabel: timeLabel,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MochiMessagesTableTable, MochiMessagesTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $MochiMessagesTableTable,
                    MochiMessagesTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MochiMessagesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MochiMessagesTableTable,
      MochiMessagesTableData,
      $$MochiMessagesTableTableFilterComposer,
      $$MochiMessagesTableTableOrderingComposer,
      $$MochiMessagesTableTableAnnotationComposer,
      $$MochiMessagesTableTableCreateCompanionBuilder,
      $$MochiMessagesTableTableUpdateCompanionBuilder,
      (
        MochiMessagesTableData,
        BaseReferences<
          _$AppDatabase,
          $MochiMessagesTableTable,
          MochiMessagesTableData
        >,
      ),
      MochiMessagesTableData,
      PrefetchHooks Function()
    >;
typedef $$OfflineSyncActionsTableTableCreateCompanionBuilder =
    OfflineSyncActionsTableCompanion Function({
      required String id,
      required String actionType,
      required String payloadJson,
      required String timestamp,
      Value<int> rowid,
    });
typedef $$OfflineSyncActionsTableTableUpdateCompanionBuilder =
    OfflineSyncActionsTableCompanion Function({
      Value<String> id,
      Value<String> actionType,
      Value<String> payloadJson,
      Value<String> timestamp,
      Value<int> rowid,
    });

class $$OfflineSyncActionsTableTableFilterComposer
    extends Composer<_$AppDatabase, $OfflineSyncActionsTableTable> {
  $$OfflineSyncActionsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OfflineSyncActionsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflineSyncActionsTableTable> {
  $$OfflineSyncActionsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OfflineSyncActionsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflineSyncActionsTableTable> {
  $$OfflineSyncActionsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get actionType => $composableBuilder(
    column: $table.actionType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);
}

class $$OfflineSyncActionsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OfflineSyncActionsTableTable,
          OfflineSyncActionsTableData,
          $$OfflineSyncActionsTableTableFilterComposer,
          $$OfflineSyncActionsTableTableOrderingComposer,
          $$OfflineSyncActionsTableTableAnnotationComposer,
          $$OfflineSyncActionsTableTableCreateCompanionBuilder,
          $$OfflineSyncActionsTableTableUpdateCompanionBuilder,
          (
            OfflineSyncActionsTableData,
            BaseReferences<
              _$AppDatabase,
              $OfflineSyncActionsTableTable,
              OfflineSyncActionsTableData
            >,
          ),
          OfflineSyncActionsTableData,
          PrefetchHooks Function()
        > {
  $$OfflineSyncActionsTableTableTableManager(
    _$AppDatabase db,
    $OfflineSyncActionsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflineSyncActionsTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$OfflineSyncActionsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$OfflineSyncActionsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> actionType = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> timestamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OfflineSyncActionsTableCompanion(
                id: id,
                actionType: actionType,
                payloadJson: payloadJson,
                timestamp: timestamp,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String actionType,
                required String payloadJson,
                required String timestamp,
                Value<int> rowid = const Value.absent(),
              }) => OfflineSyncActionsTableCompanion.insert(
                id: id,
                actionType: actionType,
                payloadJson: payloadJson,
                timestamp: timestamp,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $OfflineSyncActionsTableTable,
                    OfflineSyncActionsTableData
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $OfflineSyncActionsTableTable,
                    OfflineSyncActionsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OfflineSyncActionsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OfflineSyncActionsTableTable,
      OfflineSyncActionsTableData,
      $$OfflineSyncActionsTableTableFilterComposer,
      $$OfflineSyncActionsTableTableOrderingComposer,
      $$OfflineSyncActionsTableTableAnnotationComposer,
      $$OfflineSyncActionsTableTableCreateCompanionBuilder,
      $$OfflineSyncActionsTableTableUpdateCompanionBuilder,
      (
        OfflineSyncActionsTableData,
        BaseReferences<
          _$AppDatabase,
          $OfflineSyncActionsTableTable,
          OfflineSyncActionsTableData
        >,
      ),
      OfflineSyncActionsTableData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$MochiMessagesTableTableTableManager get mochiMessagesTable =>
      $$MochiMessagesTableTableTableManager(_db, _db.mochiMessagesTable);
  $$OfflineSyncActionsTableTableTableManager get offlineSyncActionsTable =>
      $$OfflineSyncActionsTableTableTableManager(
        _db,
        _db.offlineSyncActionsTable,
      );
}
