// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $PeopleTable extends People with TableInfo<$PeopleTable, Person> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeopleTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightCmMeta = const VerificationMeta(
    'heightCm',
  );
  @override
  late final GeneratedColumn<double> heightCm = GeneratedColumn<double>(
    'height_cm',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startKgMeta = const VerificationMeta(
    'startKg',
  );
  @override
  late final GeneratedColumn<double> startKg = GeneratedColumn<double>(
    'start_kg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goalKgMeta = const VerificationMeta('goalKg');
  @override
  late final GeneratedColumn<double> goalKg = GeneratedColumn<double>(
    'goal_kg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kcalMinMeta = const VerificationMeta(
    'kcalMin',
  );
  @override
  late final GeneratedColumn<int> kcalMin = GeneratedColumn<int>(
    'kcal_min',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kcalMaxMeta = const VerificationMeta(
    'kcalMax',
  );
  @override
  late final GeneratedColumn<int> kcalMax = GeneratedColumn<int>(
    'kcal_max',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _proteinMinGMeta = const VerificationMeta(
    'proteinMinG',
  );
  @override
  late final GeneratedColumn<int> proteinMinG = GeneratedColumn<int>(
    'protein_min_g',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _proteinMaxGMeta = const VerificationMeta(
    'proteinMaxG',
  );
  @override
  late final GeneratedColumn<int> proteinMaxG = GeneratedColumn<int>(
    'protein_max_g',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fiberMinGMeta = const VerificationMeta(
    'fiberMinG',
  );
  @override
  late final GeneratedColumn<int> fiberMinG = GeneratedColumn<int>(
    'fiber_min_g',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _portionFactorMeta = const VerificationMeta(
    'portionFactor',
  );
  @override
  late final GeneratedColumn<double> portionFactor = GeneratedColumn<double>(
    'portion_factor',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _exclusionsJsonMeta = const VerificationMeta(
    'exclusionsJson',
  );
  @override
  late final GeneratedColumn<String> exclusionsJson = GeneratedColumn<String>(
    'exclusions_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _ttcSafetyMeta = const VerificationMeta(
    'ttcSafety',
  );
  @override
  late final GeneratedColumn<bool> ttcSafety = GeneratedColumn<bool>(
    'ttc_safety',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ttc_safety" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    name,
    heightCm,
    startKg,
    goalKg,
    kcalMin,
    kcalMax,
    proteinMinG,
    proteinMaxG,
    fiberMinG,
    portionFactor,
    exclusionsJson,
    ttcSafety,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'people';
  @override
  VerificationContext validateIntegrity(
    Insertable<Person> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('height_cm')) {
      context.handle(
        _heightCmMeta,
        heightCm.isAcceptableOrUnknown(data['height_cm']!, _heightCmMeta),
      );
    }
    if (data.containsKey('start_kg')) {
      context.handle(
        _startKgMeta,
        startKg.isAcceptableOrUnknown(data['start_kg']!, _startKgMeta),
      );
    }
    if (data.containsKey('goal_kg')) {
      context.handle(
        _goalKgMeta,
        goalKg.isAcceptableOrUnknown(data['goal_kg']!, _goalKgMeta),
      );
    }
    if (data.containsKey('kcal_min')) {
      context.handle(
        _kcalMinMeta,
        kcalMin.isAcceptableOrUnknown(data['kcal_min']!, _kcalMinMeta),
      );
    }
    if (data.containsKey('kcal_max')) {
      context.handle(
        _kcalMaxMeta,
        kcalMax.isAcceptableOrUnknown(data['kcal_max']!, _kcalMaxMeta),
      );
    }
    if (data.containsKey('protein_min_g')) {
      context.handle(
        _proteinMinGMeta,
        proteinMinG.isAcceptableOrUnknown(
          data['protein_min_g']!,
          _proteinMinGMeta,
        ),
      );
    }
    if (data.containsKey('protein_max_g')) {
      context.handle(
        _proteinMaxGMeta,
        proteinMaxG.isAcceptableOrUnknown(
          data['protein_max_g']!,
          _proteinMaxGMeta,
        ),
      );
    }
    if (data.containsKey('fiber_min_g')) {
      context.handle(
        _fiberMinGMeta,
        fiberMinG.isAcceptableOrUnknown(data['fiber_min_g']!, _fiberMinGMeta),
      );
    }
    if (data.containsKey('portion_factor')) {
      context.handle(
        _portionFactorMeta,
        portionFactor.isAcceptableOrUnknown(
          data['portion_factor']!,
          _portionFactorMeta,
        ),
      );
    }
    if (data.containsKey('exclusions_json')) {
      context.handle(
        _exclusionsJsonMeta,
        exclusionsJson.isAcceptableOrUnknown(
          data['exclusions_json']!,
          _exclusionsJsonMeta,
        ),
      );
    }
    if (data.containsKey('ttc_safety')) {
      context.handle(
        _ttcSafetyMeta,
        ttcSafety.isAcceptableOrUnknown(data['ttc_safety']!, _ttcSafetyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Person map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Person(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      heightCm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}height_cm'],
      ),
      startKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}start_kg'],
      ),
      goalKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}goal_kg'],
      ),
      kcalMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}kcal_min'],
      ),
      kcalMax: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}kcal_max'],
      ),
      proteinMinG: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}protein_min_g'],
      ),
      proteinMaxG: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}protein_max_g'],
      ),
      fiberMinG: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fiber_min_g'],
      ),
      portionFactor: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}portion_factor'],
      )!,
      exclusionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exclusions_json'],
      )!,
      ttcSafety: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ttc_safety'],
      )!,
    );
  }

  @override
  $PeopleTable createAlias(String alias) {
    return $PeopleTable(attachedDatabase, alias);
  }
}

class Person extends DataClass implements Insertable<Person> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String name;
  final double? heightCm;
  final double? startKg;
  final double? goalKg;
  final int? kcalMin;
  final int? kcalMax;
  final int? proteinMinG;
  final int? proteinMaxG;
  final int? fiberMinG;

  /// Portion multiplier at the table (him 2.0, her 1.0).
  final double portionFactor;

  /// JSON list of strings: personal exclusions (e.g. "molokhia").
  final String exclusionsJson;

  /// True while trying to conceive → stricter food-safety flags.
  final bool ttcSafety;
  const Person({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.name,
    this.heightCm,
    this.startKg,
    this.goalKg,
    this.kcalMin,
    this.kcalMax,
    this.proteinMinG,
    this.proteinMaxG,
    this.fiberMinG,
    required this.portionFactor,
    required this.exclusionsJson,
    required this.ttcSafety,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || heightCm != null) {
      map['height_cm'] = Variable<double>(heightCm);
    }
    if (!nullToAbsent || startKg != null) {
      map['start_kg'] = Variable<double>(startKg);
    }
    if (!nullToAbsent || goalKg != null) {
      map['goal_kg'] = Variable<double>(goalKg);
    }
    if (!nullToAbsent || kcalMin != null) {
      map['kcal_min'] = Variable<int>(kcalMin);
    }
    if (!nullToAbsent || kcalMax != null) {
      map['kcal_max'] = Variable<int>(kcalMax);
    }
    if (!nullToAbsent || proteinMinG != null) {
      map['protein_min_g'] = Variable<int>(proteinMinG);
    }
    if (!nullToAbsent || proteinMaxG != null) {
      map['protein_max_g'] = Variable<int>(proteinMaxG);
    }
    if (!nullToAbsent || fiberMinG != null) {
      map['fiber_min_g'] = Variable<int>(fiberMinG);
    }
    map['portion_factor'] = Variable<double>(portionFactor);
    map['exclusions_json'] = Variable<String>(exclusionsJson);
    map['ttc_safety'] = Variable<bool>(ttcSafety);
    return map;
  }

  PeopleCompanion toCompanion(bool nullToAbsent) {
    return PeopleCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      name: Value(name),
      heightCm: heightCm == null && nullToAbsent
          ? const Value.absent()
          : Value(heightCm),
      startKg: startKg == null && nullToAbsent
          ? const Value.absent()
          : Value(startKg),
      goalKg: goalKg == null && nullToAbsent
          ? const Value.absent()
          : Value(goalKg),
      kcalMin: kcalMin == null && nullToAbsent
          ? const Value.absent()
          : Value(kcalMin),
      kcalMax: kcalMax == null && nullToAbsent
          ? const Value.absent()
          : Value(kcalMax),
      proteinMinG: proteinMinG == null && nullToAbsent
          ? const Value.absent()
          : Value(proteinMinG),
      proteinMaxG: proteinMaxG == null && nullToAbsent
          ? const Value.absent()
          : Value(proteinMaxG),
      fiberMinG: fiberMinG == null && nullToAbsent
          ? const Value.absent()
          : Value(fiberMinG),
      portionFactor: Value(portionFactor),
      exclusionsJson: Value(exclusionsJson),
      ttcSafety: Value(ttcSafety),
    );
  }

  factory Person.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Person(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      name: serializer.fromJson<String>(json['name']),
      heightCm: serializer.fromJson<double?>(json['heightCm']),
      startKg: serializer.fromJson<double?>(json['startKg']),
      goalKg: serializer.fromJson<double?>(json['goalKg']),
      kcalMin: serializer.fromJson<int?>(json['kcalMin']),
      kcalMax: serializer.fromJson<int?>(json['kcalMax']),
      proteinMinG: serializer.fromJson<int?>(json['proteinMinG']),
      proteinMaxG: serializer.fromJson<int?>(json['proteinMaxG']),
      fiberMinG: serializer.fromJson<int?>(json['fiberMinG']),
      portionFactor: serializer.fromJson<double>(json['portionFactor']),
      exclusionsJson: serializer.fromJson<String>(json['exclusionsJson']),
      ttcSafety: serializer.fromJson<bool>(json['ttcSafety']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'name': serializer.toJson<String>(name),
      'heightCm': serializer.toJson<double?>(heightCm),
      'startKg': serializer.toJson<double?>(startKg),
      'goalKg': serializer.toJson<double?>(goalKg),
      'kcalMin': serializer.toJson<int?>(kcalMin),
      'kcalMax': serializer.toJson<int?>(kcalMax),
      'proteinMinG': serializer.toJson<int?>(proteinMinG),
      'proteinMaxG': serializer.toJson<int?>(proteinMaxG),
      'fiberMinG': serializer.toJson<int?>(fiberMinG),
      'portionFactor': serializer.toJson<double>(portionFactor),
      'exclusionsJson': serializer.toJson<String>(exclusionsJson),
      'ttcSafety': serializer.toJson<bool>(ttcSafety),
    };
  }

  Person copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? name,
    Value<double?> heightCm = const Value.absent(),
    Value<double?> startKg = const Value.absent(),
    Value<double?> goalKg = const Value.absent(),
    Value<int?> kcalMin = const Value.absent(),
    Value<int?> kcalMax = const Value.absent(),
    Value<int?> proteinMinG = const Value.absent(),
    Value<int?> proteinMaxG = const Value.absent(),
    Value<int?> fiberMinG = const Value.absent(),
    double? portionFactor,
    String? exclusionsJson,
    bool? ttcSafety,
  }) => Person(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    name: name ?? this.name,
    heightCm: heightCm.present ? heightCm.value : this.heightCm,
    startKg: startKg.present ? startKg.value : this.startKg,
    goalKg: goalKg.present ? goalKg.value : this.goalKg,
    kcalMin: kcalMin.present ? kcalMin.value : this.kcalMin,
    kcalMax: kcalMax.present ? kcalMax.value : this.kcalMax,
    proteinMinG: proteinMinG.present ? proteinMinG.value : this.proteinMinG,
    proteinMaxG: proteinMaxG.present ? proteinMaxG.value : this.proteinMaxG,
    fiberMinG: fiberMinG.present ? fiberMinG.value : this.fiberMinG,
    portionFactor: portionFactor ?? this.portionFactor,
    exclusionsJson: exclusionsJson ?? this.exclusionsJson,
    ttcSafety: ttcSafety ?? this.ttcSafety,
  );
  Person copyWithCompanion(PeopleCompanion data) {
    return Person(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      name: data.name.present ? data.name.value : this.name,
      heightCm: data.heightCm.present ? data.heightCm.value : this.heightCm,
      startKg: data.startKg.present ? data.startKg.value : this.startKg,
      goalKg: data.goalKg.present ? data.goalKg.value : this.goalKg,
      kcalMin: data.kcalMin.present ? data.kcalMin.value : this.kcalMin,
      kcalMax: data.kcalMax.present ? data.kcalMax.value : this.kcalMax,
      proteinMinG: data.proteinMinG.present
          ? data.proteinMinG.value
          : this.proteinMinG,
      proteinMaxG: data.proteinMaxG.present
          ? data.proteinMaxG.value
          : this.proteinMaxG,
      fiberMinG: data.fiberMinG.present ? data.fiberMinG.value : this.fiberMinG,
      portionFactor: data.portionFactor.present
          ? data.portionFactor.value
          : this.portionFactor,
      exclusionsJson: data.exclusionsJson.present
          ? data.exclusionsJson.value
          : this.exclusionsJson,
      ttcSafety: data.ttcSafety.present ? data.ttcSafety.value : this.ttcSafety,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Person(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('heightCm: $heightCm, ')
          ..write('startKg: $startKg, ')
          ..write('goalKg: $goalKg, ')
          ..write('kcalMin: $kcalMin, ')
          ..write('kcalMax: $kcalMax, ')
          ..write('proteinMinG: $proteinMinG, ')
          ..write('proteinMaxG: $proteinMaxG, ')
          ..write('fiberMinG: $fiberMinG, ')
          ..write('portionFactor: $portionFactor, ')
          ..write('exclusionsJson: $exclusionsJson, ')
          ..write('ttcSafety: $ttcSafety')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    name,
    heightCm,
    startKg,
    goalKg,
    kcalMin,
    kcalMax,
    proteinMinG,
    proteinMaxG,
    fiberMinG,
    portionFactor,
    exclusionsJson,
    ttcSafety,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Person &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.name == this.name &&
          other.heightCm == this.heightCm &&
          other.startKg == this.startKg &&
          other.goalKg == this.goalKg &&
          other.kcalMin == this.kcalMin &&
          other.kcalMax == this.kcalMax &&
          other.proteinMinG == this.proteinMinG &&
          other.proteinMaxG == this.proteinMaxG &&
          other.fiberMinG == this.fiberMinG &&
          other.portionFactor == this.portionFactor &&
          other.exclusionsJson == this.exclusionsJson &&
          other.ttcSafety == this.ttcSafety);
}

class PeopleCompanion extends UpdateCompanion<Person> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> name;
  final Value<double?> heightCm;
  final Value<double?> startKg;
  final Value<double?> goalKg;
  final Value<int?> kcalMin;
  final Value<int?> kcalMax;
  final Value<int?> proteinMinG;
  final Value<int?> proteinMaxG;
  final Value<int?> fiberMinG;
  final Value<double> portionFactor;
  final Value<String> exclusionsJson;
  final Value<bool> ttcSafety;
  final Value<int> rowid;
  const PeopleCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.name = const Value.absent(),
    this.heightCm = const Value.absent(),
    this.startKg = const Value.absent(),
    this.goalKg = const Value.absent(),
    this.kcalMin = const Value.absent(),
    this.kcalMax = const Value.absent(),
    this.proteinMinG = const Value.absent(),
    this.proteinMaxG = const Value.absent(),
    this.fiberMinG = const Value.absent(),
    this.portionFactor = const Value.absent(),
    this.exclusionsJson = const Value.absent(),
    this.ttcSafety = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PeopleCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String name,
    this.heightCm = const Value.absent(),
    this.startKg = const Value.absent(),
    this.goalKg = const Value.absent(),
    this.kcalMin = const Value.absent(),
    this.kcalMax = const Value.absent(),
    this.proteinMinG = const Value.absent(),
    this.proteinMaxG = const Value.absent(),
    this.fiberMinG = const Value.absent(),
    this.portionFactor = const Value.absent(),
    this.exclusionsJson = const Value.absent(),
    this.ttcSafety = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<Person> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? name,
    Expression<double>? heightCm,
    Expression<double>? startKg,
    Expression<double>? goalKg,
    Expression<int>? kcalMin,
    Expression<int>? kcalMax,
    Expression<int>? proteinMinG,
    Expression<int>? proteinMaxG,
    Expression<int>? fiberMinG,
    Expression<double>? portionFactor,
    Expression<String>? exclusionsJson,
    Expression<bool>? ttcSafety,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (name != null) 'name': name,
      if (heightCm != null) 'height_cm': heightCm,
      if (startKg != null) 'start_kg': startKg,
      if (goalKg != null) 'goal_kg': goalKg,
      if (kcalMin != null) 'kcal_min': kcalMin,
      if (kcalMax != null) 'kcal_max': kcalMax,
      if (proteinMinG != null) 'protein_min_g': proteinMinG,
      if (proteinMaxG != null) 'protein_max_g': proteinMaxG,
      if (fiberMinG != null) 'fiber_min_g': fiberMinG,
      if (portionFactor != null) 'portion_factor': portionFactor,
      if (exclusionsJson != null) 'exclusions_json': exclusionsJson,
      if (ttcSafety != null) 'ttc_safety': ttcSafety,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PeopleCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? name,
    Value<double?>? heightCm,
    Value<double?>? startKg,
    Value<double?>? goalKg,
    Value<int?>? kcalMin,
    Value<int?>? kcalMax,
    Value<int?>? proteinMinG,
    Value<int?>? proteinMaxG,
    Value<int?>? fiberMinG,
    Value<double>? portionFactor,
    Value<String>? exclusionsJson,
    Value<bool>? ttcSafety,
    Value<int>? rowid,
  }) {
    return PeopleCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      name: name ?? this.name,
      heightCm: heightCm ?? this.heightCm,
      startKg: startKg ?? this.startKg,
      goalKg: goalKg ?? this.goalKg,
      kcalMin: kcalMin ?? this.kcalMin,
      kcalMax: kcalMax ?? this.kcalMax,
      proteinMinG: proteinMinG ?? this.proteinMinG,
      proteinMaxG: proteinMaxG ?? this.proteinMaxG,
      fiberMinG: fiberMinG ?? this.fiberMinG,
      portionFactor: portionFactor ?? this.portionFactor,
      exclusionsJson: exclusionsJson ?? this.exclusionsJson,
      ttcSafety: ttcSafety ?? this.ttcSafety,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (heightCm.present) {
      map['height_cm'] = Variable<double>(heightCm.value);
    }
    if (startKg.present) {
      map['start_kg'] = Variable<double>(startKg.value);
    }
    if (goalKg.present) {
      map['goal_kg'] = Variable<double>(goalKg.value);
    }
    if (kcalMin.present) {
      map['kcal_min'] = Variable<int>(kcalMin.value);
    }
    if (kcalMax.present) {
      map['kcal_max'] = Variable<int>(kcalMax.value);
    }
    if (proteinMinG.present) {
      map['protein_min_g'] = Variable<int>(proteinMinG.value);
    }
    if (proteinMaxG.present) {
      map['protein_max_g'] = Variable<int>(proteinMaxG.value);
    }
    if (fiberMinG.present) {
      map['fiber_min_g'] = Variable<int>(fiberMinG.value);
    }
    if (portionFactor.present) {
      map['portion_factor'] = Variable<double>(portionFactor.value);
    }
    if (exclusionsJson.present) {
      map['exclusions_json'] = Variable<String>(exclusionsJson.value);
    }
    if (ttcSafety.present) {
      map['ttc_safety'] = Variable<bool>(ttcSafety.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeopleCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('heightCm: $heightCm, ')
          ..write('startKg: $startKg, ')
          ..write('goalKg: $goalKg, ')
          ..write('kcalMin: $kcalMin, ')
          ..write('kcalMax: $kcalMax, ')
          ..write('proteinMinG: $proteinMinG, ')
          ..write('proteinMaxG: $proteinMaxG, ')
          ..write('fiberMinG: $fiberMinG, ')
          ..write('portionFactor: $portionFactor, ')
          ..write('exclusionsJson: $exclusionsJson, ')
          ..write('ttcSafety: $ttcSafety, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $IngredientsTable extends Ingredients
    with TableInfo<$IngredientsTable, Ingredient> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IngredientsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _nameEnMeta = const VerificationMeta('nameEn');
  @override
  late final GeneratedColumn<String> nameEn = GeneratedColumn<String>(
    'name_en',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameArMeta = const VerificationMeta('nameAr');
  @override
  late final GeneratedColumn<String> nameAr = GeneratedColumn<String>(
    'name_ar',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _defaultShopMeta = const VerificationMeta(
    'defaultShop',
  );
  @override
  late final GeneratedColumn<String> defaultShop = GeneratedColumn<String>(
    'default_shop',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('grocery'),
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('g'),
  );
  static const VerificationMeta _gramsPerPieceMeta = const VerificationMeta(
    'gramsPerPiece',
  );
  @override
  late final GeneratedColumn<double> gramsPerPiece = GeneratedColumn<double>(
    'grams_per_piece',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kcal100Meta = const VerificationMeta(
    'kcal100',
  );
  @override
  late final GeneratedColumn<double> kcal100 = GeneratedColumn<double>(
    'kcal100',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _protein100Meta = const VerificationMeta(
    'protein100',
  );
  @override
  late final GeneratedColumn<double> protein100 = GeneratedColumn<double>(
    'protein100',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbs100Meta = const VerificationMeta(
    'carbs100',
  );
  @override
  late final GeneratedColumn<double> carbs100 = GeneratedColumn<double>(
    'carbs100',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fat100Meta = const VerificationMeta('fat100');
  @override
  late final GeneratedColumn<double> fat100 = GeneratedColumn<double>(
    'fat100',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fiber100Meta = const VerificationMeta(
    'fiber100',
  );
  @override
  late final GeneratedColumn<double> fiber100 = GeneratedColumn<double>(
    'fiber100',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nutritionSourceMeta = const VerificationMeta(
    'nutritionSource',
  );
  @override
  late final GeneratedColumn<String> nutritionSource = GeneratedColumn<String>(
    'nutrition_source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _approvedMeta = const VerificationMeta(
    'approved',
  );
  @override
  late final GeneratedColumn<bool> approved = GeneratedColumn<bool>(
    'approved',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("approved" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _flagsJsonMeta = const VerificationMeta(
    'flagsJson',
  );
  @override
  late final GeneratedColumn<String> flagsJson = GeneratedColumn<String>(
    'flags_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    nameEn,
    nameAr,
    category,
    defaultShop,
    unit,
    gramsPerPiece,
    kcal100,
    protein100,
    carbs100,
    fat100,
    fiber100,
    nutritionSource,
    role,
    approved,
    notes,
    flagsJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ingredients';
  @override
  VerificationContext validateIntegrity(
    Insertable<Ingredient> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('name_en')) {
      context.handle(
        _nameEnMeta,
        nameEn.isAcceptableOrUnknown(data['name_en']!, _nameEnMeta),
      );
    } else if (isInserting) {
      context.missing(_nameEnMeta);
    }
    if (data.containsKey('name_ar')) {
      context.handle(
        _nameArMeta,
        nameAr.isAcceptableOrUnknown(data['name_ar']!, _nameArMeta),
      );
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('default_shop')) {
      context.handle(
        _defaultShopMeta,
        defaultShop.isAcceptableOrUnknown(
          data['default_shop']!,
          _defaultShopMeta,
        ),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('grams_per_piece')) {
      context.handle(
        _gramsPerPieceMeta,
        gramsPerPiece.isAcceptableOrUnknown(
          data['grams_per_piece']!,
          _gramsPerPieceMeta,
        ),
      );
    }
    if (data.containsKey('kcal100')) {
      context.handle(
        _kcal100Meta,
        kcal100.isAcceptableOrUnknown(data['kcal100']!, _kcal100Meta),
      );
    }
    if (data.containsKey('protein100')) {
      context.handle(
        _protein100Meta,
        protein100.isAcceptableOrUnknown(data['protein100']!, _protein100Meta),
      );
    }
    if (data.containsKey('carbs100')) {
      context.handle(
        _carbs100Meta,
        carbs100.isAcceptableOrUnknown(data['carbs100']!, _carbs100Meta),
      );
    }
    if (data.containsKey('fat100')) {
      context.handle(
        _fat100Meta,
        fat100.isAcceptableOrUnknown(data['fat100']!, _fat100Meta),
      );
    }
    if (data.containsKey('fiber100')) {
      context.handle(
        _fiber100Meta,
        fiber100.isAcceptableOrUnknown(data['fiber100']!, _fiber100Meta),
      );
    }
    if (data.containsKey('nutrition_source')) {
      context.handle(
        _nutritionSourceMeta,
        nutritionSource.isAcceptableOrUnknown(
          data['nutrition_source']!,
          _nutritionSourceMeta,
        ),
      );
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    }
    if (data.containsKey('approved')) {
      context.handle(
        _approvedMeta,
        approved.isAcceptableOrUnknown(data['approved']!, _approvedMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('flags_json')) {
      context.handle(
        _flagsJsonMeta,
        flagsJson.isAcceptableOrUnknown(data['flags_json']!, _flagsJsonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Ingredient map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Ingredient(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      nameEn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_en'],
      )!,
      nameAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_ar'],
      ),
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      defaultShop: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_shop'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      gramsPerPiece: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}grams_per_piece'],
      ),
      kcal100: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}kcal100'],
      ),
      protein100: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}protein100'],
      ),
      carbs100: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}carbs100'],
      ),
      fat100: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fat100'],
      ),
      fiber100: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fiber100'],
      ),
      nutritionSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nutrition_source'],
      ),
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      ),
      approved: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}approved'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      flagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}flags_json'],
      )!,
    );
  }

  @override
  $IngredientsTable createAlias(String alias) {
    return $IngredientsTable(attachedDatabase, alias);
  }
}

class Ingredient extends DataClass implements Insertable<Ingredient> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String nameEn;
  final String? nameAr;

  /// poultry | red_meat | seafood | dairy_eggs | produce | herbs | legumes |
  /// grains_carbs | nuts_seeds | oils_fats | spices | condiments | bakery | drinks | other
  final String category;

  /// butcher | chicken_shop | fish_shop | grocery
  final String defaultShop;

  /// g | ml | pc
  final String unit;

  /// Grams per piece when unit == pc (for nutrition math).
  final double? gramsPerPiece;
  final double? kcal100;
  final double? protein100;
  final double? carbs100;
  final double? fat100;
  final double? fiber100;

  /// usda | off | egypt_table | approx | manual
  final String? nutritionSource;

  /// CORE | STAPLE | OCCASIONAL ... (from the approved pantry "Role")
  final String? role;
  final bool approved;
  final String? notes;

  /// JSON list of strings, e.g. ["allergen:oats","her_excluded"].
  final String flagsJson;
  const Ingredient({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.nameEn,
    this.nameAr,
    required this.category,
    required this.defaultShop,
    required this.unit,
    this.gramsPerPiece,
    this.kcal100,
    this.protein100,
    this.carbs100,
    this.fat100,
    this.fiber100,
    this.nutritionSource,
    this.role,
    required this.approved,
    this.notes,
    required this.flagsJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['name_en'] = Variable<String>(nameEn);
    if (!nullToAbsent || nameAr != null) {
      map['name_ar'] = Variable<String>(nameAr);
    }
    map['category'] = Variable<String>(category);
    map['default_shop'] = Variable<String>(defaultShop);
    map['unit'] = Variable<String>(unit);
    if (!nullToAbsent || gramsPerPiece != null) {
      map['grams_per_piece'] = Variable<double>(gramsPerPiece);
    }
    if (!nullToAbsent || kcal100 != null) {
      map['kcal100'] = Variable<double>(kcal100);
    }
    if (!nullToAbsent || protein100 != null) {
      map['protein100'] = Variable<double>(protein100);
    }
    if (!nullToAbsent || carbs100 != null) {
      map['carbs100'] = Variable<double>(carbs100);
    }
    if (!nullToAbsent || fat100 != null) {
      map['fat100'] = Variable<double>(fat100);
    }
    if (!nullToAbsent || fiber100 != null) {
      map['fiber100'] = Variable<double>(fiber100);
    }
    if (!nullToAbsent || nutritionSource != null) {
      map['nutrition_source'] = Variable<String>(nutritionSource);
    }
    if (!nullToAbsent || role != null) {
      map['role'] = Variable<String>(role);
    }
    map['approved'] = Variable<bool>(approved);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['flags_json'] = Variable<String>(flagsJson);
    return map;
  }

  IngredientsCompanion toCompanion(bool nullToAbsent) {
    return IngredientsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      nameEn: Value(nameEn),
      nameAr: nameAr == null && nullToAbsent
          ? const Value.absent()
          : Value(nameAr),
      category: Value(category),
      defaultShop: Value(defaultShop),
      unit: Value(unit),
      gramsPerPiece: gramsPerPiece == null && nullToAbsent
          ? const Value.absent()
          : Value(gramsPerPiece),
      kcal100: kcal100 == null && nullToAbsent
          ? const Value.absent()
          : Value(kcal100),
      protein100: protein100 == null && nullToAbsent
          ? const Value.absent()
          : Value(protein100),
      carbs100: carbs100 == null && nullToAbsent
          ? const Value.absent()
          : Value(carbs100),
      fat100: fat100 == null && nullToAbsent
          ? const Value.absent()
          : Value(fat100),
      fiber100: fiber100 == null && nullToAbsent
          ? const Value.absent()
          : Value(fiber100),
      nutritionSource: nutritionSource == null && nullToAbsent
          ? const Value.absent()
          : Value(nutritionSource),
      role: role == null && nullToAbsent ? const Value.absent() : Value(role),
      approved: Value(approved),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      flagsJson: Value(flagsJson),
    );
  }

  factory Ingredient.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Ingredient(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      nameEn: serializer.fromJson<String>(json['nameEn']),
      nameAr: serializer.fromJson<String?>(json['nameAr']),
      category: serializer.fromJson<String>(json['category']),
      defaultShop: serializer.fromJson<String>(json['defaultShop']),
      unit: serializer.fromJson<String>(json['unit']),
      gramsPerPiece: serializer.fromJson<double?>(json['gramsPerPiece']),
      kcal100: serializer.fromJson<double?>(json['kcal100']),
      protein100: serializer.fromJson<double?>(json['protein100']),
      carbs100: serializer.fromJson<double?>(json['carbs100']),
      fat100: serializer.fromJson<double?>(json['fat100']),
      fiber100: serializer.fromJson<double?>(json['fiber100']),
      nutritionSource: serializer.fromJson<String?>(json['nutritionSource']),
      role: serializer.fromJson<String?>(json['role']),
      approved: serializer.fromJson<bool>(json['approved']),
      notes: serializer.fromJson<String?>(json['notes']),
      flagsJson: serializer.fromJson<String>(json['flagsJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'nameEn': serializer.toJson<String>(nameEn),
      'nameAr': serializer.toJson<String?>(nameAr),
      'category': serializer.toJson<String>(category),
      'defaultShop': serializer.toJson<String>(defaultShop),
      'unit': serializer.toJson<String>(unit),
      'gramsPerPiece': serializer.toJson<double?>(gramsPerPiece),
      'kcal100': serializer.toJson<double?>(kcal100),
      'protein100': serializer.toJson<double?>(protein100),
      'carbs100': serializer.toJson<double?>(carbs100),
      'fat100': serializer.toJson<double?>(fat100),
      'fiber100': serializer.toJson<double?>(fiber100),
      'nutritionSource': serializer.toJson<String?>(nutritionSource),
      'role': serializer.toJson<String?>(role),
      'approved': serializer.toJson<bool>(approved),
      'notes': serializer.toJson<String?>(notes),
      'flagsJson': serializer.toJson<String>(flagsJson),
    };
  }

  Ingredient copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? nameEn,
    Value<String?> nameAr = const Value.absent(),
    String? category,
    String? defaultShop,
    String? unit,
    Value<double?> gramsPerPiece = const Value.absent(),
    Value<double?> kcal100 = const Value.absent(),
    Value<double?> protein100 = const Value.absent(),
    Value<double?> carbs100 = const Value.absent(),
    Value<double?> fat100 = const Value.absent(),
    Value<double?> fiber100 = const Value.absent(),
    Value<String?> nutritionSource = const Value.absent(),
    Value<String?> role = const Value.absent(),
    bool? approved,
    Value<String?> notes = const Value.absent(),
    String? flagsJson,
  }) => Ingredient(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    nameEn: nameEn ?? this.nameEn,
    nameAr: nameAr.present ? nameAr.value : this.nameAr,
    category: category ?? this.category,
    defaultShop: defaultShop ?? this.defaultShop,
    unit: unit ?? this.unit,
    gramsPerPiece: gramsPerPiece.present
        ? gramsPerPiece.value
        : this.gramsPerPiece,
    kcal100: kcal100.present ? kcal100.value : this.kcal100,
    protein100: protein100.present ? protein100.value : this.protein100,
    carbs100: carbs100.present ? carbs100.value : this.carbs100,
    fat100: fat100.present ? fat100.value : this.fat100,
    fiber100: fiber100.present ? fiber100.value : this.fiber100,
    nutritionSource: nutritionSource.present
        ? nutritionSource.value
        : this.nutritionSource,
    role: role.present ? role.value : this.role,
    approved: approved ?? this.approved,
    notes: notes.present ? notes.value : this.notes,
    flagsJson: flagsJson ?? this.flagsJson,
  );
  Ingredient copyWithCompanion(IngredientsCompanion data) {
    return Ingredient(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      nameEn: data.nameEn.present ? data.nameEn.value : this.nameEn,
      nameAr: data.nameAr.present ? data.nameAr.value : this.nameAr,
      category: data.category.present ? data.category.value : this.category,
      defaultShop: data.defaultShop.present
          ? data.defaultShop.value
          : this.defaultShop,
      unit: data.unit.present ? data.unit.value : this.unit,
      gramsPerPiece: data.gramsPerPiece.present
          ? data.gramsPerPiece.value
          : this.gramsPerPiece,
      kcal100: data.kcal100.present ? data.kcal100.value : this.kcal100,
      protein100: data.protein100.present
          ? data.protein100.value
          : this.protein100,
      carbs100: data.carbs100.present ? data.carbs100.value : this.carbs100,
      fat100: data.fat100.present ? data.fat100.value : this.fat100,
      fiber100: data.fiber100.present ? data.fiber100.value : this.fiber100,
      nutritionSource: data.nutritionSource.present
          ? data.nutritionSource.value
          : this.nutritionSource,
      role: data.role.present ? data.role.value : this.role,
      approved: data.approved.present ? data.approved.value : this.approved,
      notes: data.notes.present ? data.notes.value : this.notes,
      flagsJson: data.flagsJson.present ? data.flagsJson.value : this.flagsJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Ingredient(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('nameEn: $nameEn, ')
          ..write('nameAr: $nameAr, ')
          ..write('category: $category, ')
          ..write('defaultShop: $defaultShop, ')
          ..write('unit: $unit, ')
          ..write('gramsPerPiece: $gramsPerPiece, ')
          ..write('kcal100: $kcal100, ')
          ..write('protein100: $protein100, ')
          ..write('carbs100: $carbs100, ')
          ..write('fat100: $fat100, ')
          ..write('fiber100: $fiber100, ')
          ..write('nutritionSource: $nutritionSource, ')
          ..write('role: $role, ')
          ..write('approved: $approved, ')
          ..write('notes: $notes, ')
          ..write('flagsJson: $flagsJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    nameEn,
    nameAr,
    category,
    defaultShop,
    unit,
    gramsPerPiece,
    kcal100,
    protein100,
    carbs100,
    fat100,
    fiber100,
    nutritionSource,
    role,
    approved,
    notes,
    flagsJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Ingredient &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.nameEn == this.nameEn &&
          other.nameAr == this.nameAr &&
          other.category == this.category &&
          other.defaultShop == this.defaultShop &&
          other.unit == this.unit &&
          other.gramsPerPiece == this.gramsPerPiece &&
          other.kcal100 == this.kcal100 &&
          other.protein100 == this.protein100 &&
          other.carbs100 == this.carbs100 &&
          other.fat100 == this.fat100 &&
          other.fiber100 == this.fiber100 &&
          other.nutritionSource == this.nutritionSource &&
          other.role == this.role &&
          other.approved == this.approved &&
          other.notes == this.notes &&
          other.flagsJson == this.flagsJson);
}

class IngredientsCompanion extends UpdateCompanion<Ingredient> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> nameEn;
  final Value<String?> nameAr;
  final Value<String> category;
  final Value<String> defaultShop;
  final Value<String> unit;
  final Value<double?> gramsPerPiece;
  final Value<double?> kcal100;
  final Value<double?> protein100;
  final Value<double?> carbs100;
  final Value<double?> fat100;
  final Value<double?> fiber100;
  final Value<String?> nutritionSource;
  final Value<String?> role;
  final Value<bool> approved;
  final Value<String?> notes;
  final Value<String> flagsJson;
  final Value<int> rowid;
  const IngredientsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.nameEn = const Value.absent(),
    this.nameAr = const Value.absent(),
    this.category = const Value.absent(),
    this.defaultShop = const Value.absent(),
    this.unit = const Value.absent(),
    this.gramsPerPiece = const Value.absent(),
    this.kcal100 = const Value.absent(),
    this.protein100 = const Value.absent(),
    this.carbs100 = const Value.absent(),
    this.fat100 = const Value.absent(),
    this.fiber100 = const Value.absent(),
    this.nutritionSource = const Value.absent(),
    this.role = const Value.absent(),
    this.approved = const Value.absent(),
    this.notes = const Value.absent(),
    this.flagsJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IngredientsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String nameEn,
    this.nameAr = const Value.absent(),
    required String category,
    this.defaultShop = const Value.absent(),
    this.unit = const Value.absent(),
    this.gramsPerPiece = const Value.absent(),
    this.kcal100 = const Value.absent(),
    this.protein100 = const Value.absent(),
    this.carbs100 = const Value.absent(),
    this.fat100 = const Value.absent(),
    this.fiber100 = const Value.absent(),
    this.nutritionSource = const Value.absent(),
    this.role = const Value.absent(),
    this.approved = const Value.absent(),
    this.notes = const Value.absent(),
    this.flagsJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nameEn = Value(nameEn),
       category = Value(category);
  static Insertable<Ingredient> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? nameEn,
    Expression<String>? nameAr,
    Expression<String>? category,
    Expression<String>? defaultShop,
    Expression<String>? unit,
    Expression<double>? gramsPerPiece,
    Expression<double>? kcal100,
    Expression<double>? protein100,
    Expression<double>? carbs100,
    Expression<double>? fat100,
    Expression<double>? fiber100,
    Expression<String>? nutritionSource,
    Expression<String>? role,
    Expression<bool>? approved,
    Expression<String>? notes,
    Expression<String>? flagsJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (nameEn != null) 'name_en': nameEn,
      if (nameAr != null) 'name_ar': nameAr,
      if (category != null) 'category': category,
      if (defaultShop != null) 'default_shop': defaultShop,
      if (unit != null) 'unit': unit,
      if (gramsPerPiece != null) 'grams_per_piece': gramsPerPiece,
      if (kcal100 != null) 'kcal100': kcal100,
      if (protein100 != null) 'protein100': protein100,
      if (carbs100 != null) 'carbs100': carbs100,
      if (fat100 != null) 'fat100': fat100,
      if (fiber100 != null) 'fiber100': fiber100,
      if (nutritionSource != null) 'nutrition_source': nutritionSource,
      if (role != null) 'role': role,
      if (approved != null) 'approved': approved,
      if (notes != null) 'notes': notes,
      if (flagsJson != null) 'flags_json': flagsJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IngredientsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? nameEn,
    Value<String?>? nameAr,
    Value<String>? category,
    Value<String>? defaultShop,
    Value<String>? unit,
    Value<double?>? gramsPerPiece,
    Value<double?>? kcal100,
    Value<double?>? protein100,
    Value<double?>? carbs100,
    Value<double?>? fat100,
    Value<double?>? fiber100,
    Value<String?>? nutritionSource,
    Value<String?>? role,
    Value<bool>? approved,
    Value<String?>? notes,
    Value<String>? flagsJson,
    Value<int>? rowid,
  }) {
    return IngredientsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      nameEn: nameEn ?? this.nameEn,
      nameAr: nameAr ?? this.nameAr,
      category: category ?? this.category,
      defaultShop: defaultShop ?? this.defaultShop,
      unit: unit ?? this.unit,
      gramsPerPiece: gramsPerPiece ?? this.gramsPerPiece,
      kcal100: kcal100 ?? this.kcal100,
      protein100: protein100 ?? this.protein100,
      carbs100: carbs100 ?? this.carbs100,
      fat100: fat100 ?? this.fat100,
      fiber100: fiber100 ?? this.fiber100,
      nutritionSource: nutritionSource ?? this.nutritionSource,
      role: role ?? this.role,
      approved: approved ?? this.approved,
      notes: notes ?? this.notes,
      flagsJson: flagsJson ?? this.flagsJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (nameEn.present) {
      map['name_en'] = Variable<String>(nameEn.value);
    }
    if (nameAr.present) {
      map['name_ar'] = Variable<String>(nameAr.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (defaultShop.present) {
      map['default_shop'] = Variable<String>(defaultShop.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (gramsPerPiece.present) {
      map['grams_per_piece'] = Variable<double>(gramsPerPiece.value);
    }
    if (kcal100.present) {
      map['kcal100'] = Variable<double>(kcal100.value);
    }
    if (protein100.present) {
      map['protein100'] = Variable<double>(protein100.value);
    }
    if (carbs100.present) {
      map['carbs100'] = Variable<double>(carbs100.value);
    }
    if (fat100.present) {
      map['fat100'] = Variable<double>(fat100.value);
    }
    if (fiber100.present) {
      map['fiber100'] = Variable<double>(fiber100.value);
    }
    if (nutritionSource.present) {
      map['nutrition_source'] = Variable<String>(nutritionSource.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (approved.present) {
      map['approved'] = Variable<bool>(approved.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (flagsJson.present) {
      map['flags_json'] = Variable<String>(flagsJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IngredientsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('nameEn: $nameEn, ')
          ..write('nameAr: $nameAr, ')
          ..write('category: $category, ')
          ..write('defaultShop: $defaultShop, ')
          ..write('unit: $unit, ')
          ..write('gramsPerPiece: $gramsPerPiece, ')
          ..write('kcal100: $kcal100, ')
          ..write('protein100: $protein100, ')
          ..write('carbs100: $carbs100, ')
          ..write('fat100: $fat100, ')
          ..write('fiber100: $fiber100, ')
          ..write('nutritionSource: $nutritionSource, ')
          ..write('role: $role, ')
          ..write('approved: $approved, ')
          ..write('notes: $notes, ')
          ..write('flagsJson: $flagsJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SubstitutionsTable extends Substitutions
    with TableInfo<$SubstitutionsTable, Substitution> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubstitutionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _fromNameMeta = const VerificationMeta(
    'fromName',
  );
  @override
  late final GeneratedColumn<String> fromName = GeneratedColumn<String>(
    'from_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toNameMeta = const VerificationMeta('toName');
  @override
  late final GeneratedColumn<String> toName = GeneratedColumn<String>(
    'to_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    fromName,
    toName,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'substitutions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Substitution> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('from_name')) {
      context.handle(
        _fromNameMeta,
        fromName.isAcceptableOrUnknown(data['from_name']!, _fromNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fromNameMeta);
    }
    if (data.containsKey('to_name')) {
      context.handle(
        _toNameMeta,
        toName.isAcceptableOrUnknown(data['to_name']!, _toNameMeta),
      );
    } else if (isInserting) {
      context.missing(_toNameMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Substitution map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Substitution(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      fromName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}from_name'],
      )!,
      toName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_name'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $SubstitutionsTable createAlias(String alias) {
    return $SubstitutionsTable(attachedDatabase, alias);
  }
}

class Substitution extends DataClass implements Insertable<Substitution> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String fromName;
  final String toName;
  final String? note;
  const Substitution({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.fromName,
    required this.toName,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['from_name'] = Variable<String>(fromName);
    map['to_name'] = Variable<String>(toName);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  SubstitutionsCompanion toCompanion(bool nullToAbsent) {
    return SubstitutionsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      fromName: Value(fromName),
      toName: Value(toName),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory Substitution.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Substitution(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      fromName: serializer.fromJson<String>(json['fromName']),
      toName: serializer.fromJson<String>(json['toName']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'fromName': serializer.toJson<String>(fromName),
      'toName': serializer.toJson<String>(toName),
      'note': serializer.toJson<String?>(note),
    };
  }

  Substitution copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? fromName,
    String? toName,
    Value<String?> note = const Value.absent(),
  }) => Substitution(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    fromName: fromName ?? this.fromName,
    toName: toName ?? this.toName,
    note: note.present ? note.value : this.note,
  );
  Substitution copyWithCompanion(SubstitutionsCompanion data) {
    return Substitution(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      fromName: data.fromName.present ? data.fromName.value : this.fromName,
      toName: data.toName.present ? data.toName.value : this.toName,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Substitution(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('fromName: $fromName, ')
          ..write('toName: $toName, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, updatedAt, deleted, fromName, toName, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Substitution &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.fromName == this.fromName &&
          other.toName == this.toName &&
          other.note == this.note);
}

class SubstitutionsCompanion extends UpdateCompanion<Substitution> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> fromName;
  final Value<String> toName;
  final Value<String?> note;
  final Value<int> rowid;
  const SubstitutionsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.fromName = const Value.absent(),
    this.toName = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SubstitutionsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String fromName,
    required String toName,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       fromName = Value(fromName),
       toName = Value(toName);
  static Insertable<Substitution> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? fromName,
    Expression<String>? toName,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (fromName != null) 'from_name': fromName,
      if (toName != null) 'to_name': toName,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SubstitutionsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? fromName,
    Value<String>? toName,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return SubstitutionsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      fromName: fromName ?? this.fromName,
      toName: toName ?? this.toName,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (fromName.present) {
      map['from_name'] = Variable<String>(fromName.value);
    }
    if (toName.present) {
      map['to_name'] = Variable<String>(toName.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubstitutionsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('fromName: $fromName, ')
          ..write('toName: $toName, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ComponentsTable extends Components
    with TableInfo<$ComponentsTable, Component> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ComponentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameArMeta = const VerificationMeta('nameAr');
  @override
  late final GeneratedColumn<String> nameAr = GeneratedColumn<String>(
    'name_ar',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ingredientsJsonMeta = const VerificationMeta(
    'ingredientsJson',
  );
  @override
  late final GeneratedColumn<String> ingredientsJson = GeneratedColumn<String>(
    'ingredients_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _stepsJsonMeta = const VerificationMeta(
    'stepsJson',
  );
  @override
  late final GeneratedColumn<String> stepsJson = GeneratedColumn<String>(
    'steps_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _keepsDaysMeta = const VerificationMeta(
    'keepsDays',
  );
  @override
  late final GeneratedColumn<int> keepsDays = GeneratedColumn<int>(
    'keeps_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _freezableMeta = const VerificationMeta(
    'freezable',
  );
  @override
  late final GeneratedColumn<bool> freezable = GeneratedColumn<bool>(
    'freezable',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("freezable" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _heatMeta = const VerificationMeta('heat');
  @override
  late final GeneratedColumn<int> heat = GeneratedColumn<int>(
    'heat',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _freezerDaysMeta = const VerificationMeta(
    'freezerDays',
  );
  @override
  late final GeneratedColumn<int> freezerDays = GeneratedColumn<int>(
    'freezer_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yieldQtyMeta = const VerificationMeta(
    'yieldQty',
  );
  @override
  late final GeneratedColumn<double> yieldQty = GeneratedColumn<double>(
    'yield_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yieldUnitMeta = const VerificationMeta(
    'yieldUnit',
  );
  @override
  late final GeneratedColumn<String> yieldUnit = GeneratedColumn<String>(
    'yield_unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finishJsonMeta = const VerificationMeta(
    'finishJson',
  );
  @override
  late final GeneratedColumn<String> finishJson = GeneratedColumn<String>(
    'finish_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _prepJsonMeta = const VerificationMeta(
    'prepJson',
  );
  @override
  late final GeneratedColumn<String> prepJson = GeneratedColumn<String>(
    'prep_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    name,
    nameAr,
    role,
    ingredientsJson,
    stepsJson,
    keepsDays,
    freezable,
    heat,
    notes,
    freezerDays,
    yieldQty,
    yieldUnit,
    finishJson,
    prepJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'components';
  @override
  VerificationContext validateIntegrity(
    Insertable<Component> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('name_ar')) {
      context.handle(
        _nameArMeta,
        nameAr.isAcceptableOrUnknown(data['name_ar']!, _nameArMeta),
      );
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('ingredients_json')) {
      context.handle(
        _ingredientsJsonMeta,
        ingredientsJson.isAcceptableOrUnknown(
          data['ingredients_json']!,
          _ingredientsJsonMeta,
        ),
      );
    }
    if (data.containsKey('steps_json')) {
      context.handle(
        _stepsJsonMeta,
        stepsJson.isAcceptableOrUnknown(data['steps_json']!, _stepsJsonMeta),
      );
    }
    if (data.containsKey('keeps_days')) {
      context.handle(
        _keepsDaysMeta,
        keepsDays.isAcceptableOrUnknown(data['keeps_days']!, _keepsDaysMeta),
      );
    }
    if (data.containsKey('freezable')) {
      context.handle(
        _freezableMeta,
        freezable.isAcceptableOrUnknown(data['freezable']!, _freezableMeta),
      );
    }
    if (data.containsKey('heat')) {
      context.handle(
        _heatMeta,
        heat.isAcceptableOrUnknown(data['heat']!, _heatMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('freezer_days')) {
      context.handle(
        _freezerDaysMeta,
        freezerDays.isAcceptableOrUnknown(
          data['freezer_days']!,
          _freezerDaysMeta,
        ),
      );
    }
    if (data.containsKey('yield_qty')) {
      context.handle(
        _yieldQtyMeta,
        yieldQty.isAcceptableOrUnknown(data['yield_qty']!, _yieldQtyMeta),
      );
    }
    if (data.containsKey('yield_unit')) {
      context.handle(
        _yieldUnitMeta,
        yieldUnit.isAcceptableOrUnknown(data['yield_unit']!, _yieldUnitMeta),
      );
    }
    if (data.containsKey('finish_json')) {
      context.handle(
        _finishJsonMeta,
        finishJson.isAcceptableOrUnknown(data['finish_json']!, _finishJsonMeta),
      );
    }
    if (data.containsKey('prep_json')) {
      context.handle(
        _prepJsonMeta,
        prepJson.isAcceptableOrUnknown(data['prep_json']!, _prepJsonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Component map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Component(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_ar'],
      ),
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      ingredientsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ingredients_json'],
      )!,
      stepsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}steps_json'],
      )!,
      keepsDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}keeps_days'],
      ),
      freezable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}freezable'],
      )!,
      heat: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}heat'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      freezerDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}freezer_days'],
      ),
      yieldQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}yield_qty'],
      ),
      yieldUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}yield_unit'],
      ),
      finishJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}finish_json'],
      ),
      prepJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prep_json'],
      ),
    );
  }

  @override
  $ComponentsTable createAlias(String alias) {
    return $ComponentsTable(attachedDatabase, alias);
  }
}

class Component extends DataClass implements Insertable<Component> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String name;
  final String? nameAr;

  /// protein | marinade | rub | sauce | side | salad | carb | garnish | base | drink
  final String role;

  /// JSON List<IngredientLine> (see models.dart)
  final String ingredientsJson;

  /// JSON List<String>
  final String stepsJson;
  final int? keepsDays;
  final bool freezable;
  final int heat;
  final String? notes;

  /// Days in the freezer when [freezable].
  final int? freezerDays;

  /// Amount one recipe (as written in ingredientsJson) makes, in [yieldUnit].
  final double? yieldQty;

  /// g | ml | pc
  final String? yieldUnit;

  /// JSON List<IngredientLine>: added at service, per full-table use.
  final String? finishJson;

  /// JSON ComponentPrep object (see models.dart). The three v2 JSON columns are nullable in Dart
  /// (so old test fixtures keep compiling) but always hold their default in the database.
  final String? prepJson;
  const Component({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.name,
    this.nameAr,
    required this.role,
    required this.ingredientsJson,
    required this.stepsJson,
    this.keepsDays,
    required this.freezable,
    required this.heat,
    this.notes,
    this.freezerDays,
    this.yieldQty,
    this.yieldUnit,
    this.finishJson,
    this.prepJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || nameAr != null) {
      map['name_ar'] = Variable<String>(nameAr);
    }
    map['role'] = Variable<String>(role);
    map['ingredients_json'] = Variable<String>(ingredientsJson);
    map['steps_json'] = Variable<String>(stepsJson);
    if (!nullToAbsent || keepsDays != null) {
      map['keeps_days'] = Variable<int>(keepsDays);
    }
    map['freezable'] = Variable<bool>(freezable);
    map['heat'] = Variable<int>(heat);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || freezerDays != null) {
      map['freezer_days'] = Variable<int>(freezerDays);
    }
    if (!nullToAbsent || yieldQty != null) {
      map['yield_qty'] = Variable<double>(yieldQty);
    }
    if (!nullToAbsent || yieldUnit != null) {
      map['yield_unit'] = Variable<String>(yieldUnit);
    }
    if (!nullToAbsent || finishJson != null) {
      map['finish_json'] = Variable<String>(finishJson);
    }
    if (!nullToAbsent || prepJson != null) {
      map['prep_json'] = Variable<String>(prepJson);
    }
    return map;
  }

  ComponentsCompanion toCompanion(bool nullToAbsent) {
    return ComponentsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      name: Value(name),
      nameAr: nameAr == null && nullToAbsent
          ? const Value.absent()
          : Value(nameAr),
      role: Value(role),
      ingredientsJson: Value(ingredientsJson),
      stepsJson: Value(stepsJson),
      keepsDays: keepsDays == null && nullToAbsent
          ? const Value.absent()
          : Value(keepsDays),
      freezable: Value(freezable),
      heat: Value(heat),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      freezerDays: freezerDays == null && nullToAbsent
          ? const Value.absent()
          : Value(freezerDays),
      yieldQty: yieldQty == null && nullToAbsent
          ? const Value.absent()
          : Value(yieldQty),
      yieldUnit: yieldUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(yieldUnit),
      finishJson: finishJson == null && nullToAbsent
          ? const Value.absent()
          : Value(finishJson),
      prepJson: prepJson == null && nullToAbsent
          ? const Value.absent()
          : Value(prepJson),
    );
  }

  factory Component.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Component(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      name: serializer.fromJson<String>(json['name']),
      nameAr: serializer.fromJson<String?>(json['nameAr']),
      role: serializer.fromJson<String>(json['role']),
      ingredientsJson: serializer.fromJson<String>(json['ingredientsJson']),
      stepsJson: serializer.fromJson<String>(json['stepsJson']),
      keepsDays: serializer.fromJson<int?>(json['keepsDays']),
      freezable: serializer.fromJson<bool>(json['freezable']),
      heat: serializer.fromJson<int>(json['heat']),
      notes: serializer.fromJson<String?>(json['notes']),
      freezerDays: serializer.fromJson<int?>(json['freezerDays']),
      yieldQty: serializer.fromJson<double?>(json['yieldQty']),
      yieldUnit: serializer.fromJson<String?>(json['yieldUnit']),
      finishJson: serializer.fromJson<String?>(json['finishJson']),
      prepJson: serializer.fromJson<String?>(json['prepJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'name': serializer.toJson<String>(name),
      'nameAr': serializer.toJson<String?>(nameAr),
      'role': serializer.toJson<String>(role),
      'ingredientsJson': serializer.toJson<String>(ingredientsJson),
      'stepsJson': serializer.toJson<String>(stepsJson),
      'keepsDays': serializer.toJson<int?>(keepsDays),
      'freezable': serializer.toJson<bool>(freezable),
      'heat': serializer.toJson<int>(heat),
      'notes': serializer.toJson<String?>(notes),
      'freezerDays': serializer.toJson<int?>(freezerDays),
      'yieldQty': serializer.toJson<double?>(yieldQty),
      'yieldUnit': serializer.toJson<String?>(yieldUnit),
      'finishJson': serializer.toJson<String?>(finishJson),
      'prepJson': serializer.toJson<String?>(prepJson),
    };
  }

  Component copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? name,
    Value<String?> nameAr = const Value.absent(),
    String? role,
    String? ingredientsJson,
    String? stepsJson,
    Value<int?> keepsDays = const Value.absent(),
    bool? freezable,
    int? heat,
    Value<String?> notes = const Value.absent(),
    Value<int?> freezerDays = const Value.absent(),
    Value<double?> yieldQty = const Value.absent(),
    Value<String?> yieldUnit = const Value.absent(),
    Value<String?> finishJson = const Value.absent(),
    Value<String?> prepJson = const Value.absent(),
  }) => Component(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    name: name ?? this.name,
    nameAr: nameAr.present ? nameAr.value : this.nameAr,
    role: role ?? this.role,
    ingredientsJson: ingredientsJson ?? this.ingredientsJson,
    stepsJson: stepsJson ?? this.stepsJson,
    keepsDays: keepsDays.present ? keepsDays.value : this.keepsDays,
    freezable: freezable ?? this.freezable,
    heat: heat ?? this.heat,
    notes: notes.present ? notes.value : this.notes,
    freezerDays: freezerDays.present ? freezerDays.value : this.freezerDays,
    yieldQty: yieldQty.present ? yieldQty.value : this.yieldQty,
    yieldUnit: yieldUnit.present ? yieldUnit.value : this.yieldUnit,
    finishJson: finishJson.present ? finishJson.value : this.finishJson,
    prepJson: prepJson.present ? prepJson.value : this.prepJson,
  );
  Component copyWithCompanion(ComponentsCompanion data) {
    return Component(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      name: data.name.present ? data.name.value : this.name,
      nameAr: data.nameAr.present ? data.nameAr.value : this.nameAr,
      role: data.role.present ? data.role.value : this.role,
      ingredientsJson: data.ingredientsJson.present
          ? data.ingredientsJson.value
          : this.ingredientsJson,
      stepsJson: data.stepsJson.present ? data.stepsJson.value : this.stepsJson,
      keepsDays: data.keepsDays.present ? data.keepsDays.value : this.keepsDays,
      freezable: data.freezable.present ? data.freezable.value : this.freezable,
      heat: data.heat.present ? data.heat.value : this.heat,
      notes: data.notes.present ? data.notes.value : this.notes,
      freezerDays: data.freezerDays.present
          ? data.freezerDays.value
          : this.freezerDays,
      yieldQty: data.yieldQty.present ? data.yieldQty.value : this.yieldQty,
      yieldUnit: data.yieldUnit.present ? data.yieldUnit.value : this.yieldUnit,
      finishJson: data.finishJson.present
          ? data.finishJson.value
          : this.finishJson,
      prepJson: data.prepJson.present ? data.prepJson.value : this.prepJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Component(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('nameAr: $nameAr, ')
          ..write('role: $role, ')
          ..write('ingredientsJson: $ingredientsJson, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('keepsDays: $keepsDays, ')
          ..write('freezable: $freezable, ')
          ..write('heat: $heat, ')
          ..write('notes: $notes, ')
          ..write('freezerDays: $freezerDays, ')
          ..write('yieldQty: $yieldQty, ')
          ..write('yieldUnit: $yieldUnit, ')
          ..write('finishJson: $finishJson, ')
          ..write('prepJson: $prepJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    name,
    nameAr,
    role,
    ingredientsJson,
    stepsJson,
    keepsDays,
    freezable,
    heat,
    notes,
    freezerDays,
    yieldQty,
    yieldUnit,
    finishJson,
    prepJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Component &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.name == this.name &&
          other.nameAr == this.nameAr &&
          other.role == this.role &&
          other.ingredientsJson == this.ingredientsJson &&
          other.stepsJson == this.stepsJson &&
          other.keepsDays == this.keepsDays &&
          other.freezable == this.freezable &&
          other.heat == this.heat &&
          other.notes == this.notes &&
          other.freezerDays == this.freezerDays &&
          other.yieldQty == this.yieldQty &&
          other.yieldUnit == this.yieldUnit &&
          other.finishJson == this.finishJson &&
          other.prepJson == this.prepJson);
}

class ComponentsCompanion extends UpdateCompanion<Component> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> name;
  final Value<String?> nameAr;
  final Value<String> role;
  final Value<String> ingredientsJson;
  final Value<String> stepsJson;
  final Value<int?> keepsDays;
  final Value<bool> freezable;
  final Value<int> heat;
  final Value<String?> notes;
  final Value<int?> freezerDays;
  final Value<double?> yieldQty;
  final Value<String?> yieldUnit;
  final Value<String?> finishJson;
  final Value<String?> prepJson;
  final Value<int> rowid;
  const ComponentsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.name = const Value.absent(),
    this.nameAr = const Value.absent(),
    this.role = const Value.absent(),
    this.ingredientsJson = const Value.absent(),
    this.stepsJson = const Value.absent(),
    this.keepsDays = const Value.absent(),
    this.freezable = const Value.absent(),
    this.heat = const Value.absent(),
    this.notes = const Value.absent(),
    this.freezerDays = const Value.absent(),
    this.yieldQty = const Value.absent(),
    this.yieldUnit = const Value.absent(),
    this.finishJson = const Value.absent(),
    this.prepJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ComponentsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String name,
    this.nameAr = const Value.absent(),
    required String role,
    this.ingredientsJson = const Value.absent(),
    this.stepsJson = const Value.absent(),
    this.keepsDays = const Value.absent(),
    this.freezable = const Value.absent(),
    this.heat = const Value.absent(),
    this.notes = const Value.absent(),
    this.freezerDays = const Value.absent(),
    this.yieldQty = const Value.absent(),
    this.yieldUnit = const Value.absent(),
    this.finishJson = const Value.absent(),
    this.prepJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       role = Value(role);
  static Insertable<Component> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? name,
    Expression<String>? nameAr,
    Expression<String>? role,
    Expression<String>? ingredientsJson,
    Expression<String>? stepsJson,
    Expression<int>? keepsDays,
    Expression<bool>? freezable,
    Expression<int>? heat,
    Expression<String>? notes,
    Expression<int>? freezerDays,
    Expression<double>? yieldQty,
    Expression<String>? yieldUnit,
    Expression<String>? finishJson,
    Expression<String>? prepJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (name != null) 'name': name,
      if (nameAr != null) 'name_ar': nameAr,
      if (role != null) 'role': role,
      if (ingredientsJson != null) 'ingredients_json': ingredientsJson,
      if (stepsJson != null) 'steps_json': stepsJson,
      if (keepsDays != null) 'keeps_days': keepsDays,
      if (freezable != null) 'freezable': freezable,
      if (heat != null) 'heat': heat,
      if (notes != null) 'notes': notes,
      if (freezerDays != null) 'freezer_days': freezerDays,
      if (yieldQty != null) 'yield_qty': yieldQty,
      if (yieldUnit != null) 'yield_unit': yieldUnit,
      if (finishJson != null) 'finish_json': finishJson,
      if (prepJson != null) 'prep_json': prepJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ComponentsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? name,
    Value<String?>? nameAr,
    Value<String>? role,
    Value<String>? ingredientsJson,
    Value<String>? stepsJson,
    Value<int?>? keepsDays,
    Value<bool>? freezable,
    Value<int>? heat,
    Value<String?>? notes,
    Value<int?>? freezerDays,
    Value<double?>? yieldQty,
    Value<String?>? yieldUnit,
    Value<String?>? finishJson,
    Value<String?>? prepJson,
    Value<int>? rowid,
  }) {
    return ComponentsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      name: name ?? this.name,
      nameAr: nameAr ?? this.nameAr,
      role: role ?? this.role,
      ingredientsJson: ingredientsJson ?? this.ingredientsJson,
      stepsJson: stepsJson ?? this.stepsJson,
      keepsDays: keepsDays ?? this.keepsDays,
      freezable: freezable ?? this.freezable,
      heat: heat ?? this.heat,
      notes: notes ?? this.notes,
      freezerDays: freezerDays ?? this.freezerDays,
      yieldQty: yieldQty ?? this.yieldQty,
      yieldUnit: yieldUnit ?? this.yieldUnit,
      finishJson: finishJson ?? this.finishJson,
      prepJson: prepJson ?? this.prepJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nameAr.present) {
      map['name_ar'] = Variable<String>(nameAr.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (ingredientsJson.present) {
      map['ingredients_json'] = Variable<String>(ingredientsJson.value);
    }
    if (stepsJson.present) {
      map['steps_json'] = Variable<String>(stepsJson.value);
    }
    if (keepsDays.present) {
      map['keeps_days'] = Variable<int>(keepsDays.value);
    }
    if (freezable.present) {
      map['freezable'] = Variable<bool>(freezable.value);
    }
    if (heat.present) {
      map['heat'] = Variable<int>(heat.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (freezerDays.present) {
      map['freezer_days'] = Variable<int>(freezerDays.value);
    }
    if (yieldQty.present) {
      map['yield_qty'] = Variable<double>(yieldQty.value);
    }
    if (yieldUnit.present) {
      map['yield_unit'] = Variable<String>(yieldUnit.value);
    }
    if (finishJson.present) {
      map['finish_json'] = Variable<String>(finishJson.value);
    }
    if (prepJson.present) {
      map['prep_json'] = Variable<String>(prepJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ComponentsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('nameAr: $nameAr, ')
          ..write('role: $role, ')
          ..write('ingredientsJson: $ingredientsJson, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('keepsDays: $keepsDays, ')
          ..write('freezable: $freezable, ')
          ..write('heat: $heat, ')
          ..write('notes: $notes, ')
          ..write('freezerDays: $freezerDays, ')
          ..write('yieldQty: $yieldQty, ')
          ..write('yieldUnit: $yieldUnit, ')
          ..write('finishJson: $finishJson, ')
          ..write('prepJson: $prepJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DishesTable extends Dishes with TableInfo<$DishesTable, Dish> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DishesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameArMeta = const VerificationMeta('nameAr');
  @override
  late final GeneratedColumn<String> nameAr = GeneratedColumn<String>(
    'name_ar',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mealTypeMeta = const VerificationMeta(
    'mealType',
  );
  @override
  late final GeneratedColumn<String> mealType = GeneratedColumn<String>(
    'meal_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _proteinTypeMeta = const VerificationMeta(
    'proteinType',
  );
  @override
  late final GeneratedColumn<String> proteinType = GeneratedColumn<String>(
    'protein_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _traditionMeta = const VerificationMeta(
    'tradition',
  );
  @override
  late final GeneratedColumn<String> tradition = GeneratedColumn<String>(
    'tradition',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heatMeta = const VerificationMeta('heat');
  @override
  late final GeneratedColumn<int> heat = GeneratedColumn<int>(
    'heat',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<String> difficulty = GeneratedColumn<String>(
    'difficulty',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('easy'),
  );
  static const VerificationMeta _activeMinMeta = const VerificationMeta(
    'activeMin',
  );
  @override
  late final GeneratedColumn<int> activeMin = GeneratedColumn<int>(
    'active_min',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalMinMeta = const VerificationMeta(
    'totalMin',
  );
  @override
  late final GeneratedColumn<int> totalMin = GeneratedColumn<int>(
    'total_min',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('manual'),
  );
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _equipmentMeta = const VerificationMeta(
    'equipment',
  );
  @override
  late final GeneratedColumn<String> equipment = GeneratedColumn<String>(
    'equipment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _summaryMeta = const VerificationMeta(
    'summary',
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _componentsJsonMeta = const VerificationMeta(
    'componentsJson',
  );
  @override
  late final GeneratedColumn<String> componentsJson = GeneratedColumn<String>(
    'components_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _ingredientsJsonMeta = const VerificationMeta(
    'ingredientsJson',
  );
  @override
  late final GeneratedColumn<String> ingredientsJson = GeneratedColumn<String>(
    'ingredients_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _stepsJsonMeta = const VerificationMeta(
    'stepsJson',
  );
  @override
  late final GeneratedColumn<String> stepsJson = GeneratedColumn<String>(
    'steps_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _prepTasksJsonMeta = const VerificationMeta(
    'prepTasksJson',
  );
  @override
  late final GeneratedColumn<String> prepTasksJson = GeneratedColumn<String>(
    'prep_tasks_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _freezerJsonMeta = const VerificationMeta(
    'freezerJson',
  );
  @override
  late final GeneratedColumn<String> freezerJson = GeneratedColumn<String>(
    'freezer_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _safetyJsonMeta = const VerificationMeta(
    'safetyJson',
  );
  @override
  late final GeneratedColumn<String> safetyJson = GeneratedColumn<String>(
    'safety_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _splitNoteMeta = const VerificationMeta(
    'splitNote',
  );
  @override
  late final GeneratedColumn<String> splitNote = GeneratedColumn<String>(
    'split_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbSideMeta = const VerificationMeta(
    'carbSide',
  );
  @override
  late final GeneratedColumn<String> carbSide = GeneratedColumn<String>(
    'carb_side',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kcalPerPortionMeta = const VerificationMeta(
    'kcalPerPortion',
  );
  @override
  late final GeneratedColumn<double> kcalPerPortion = GeneratedColumn<double>(
    'kcal_per_portion',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _proteinPerPortionMeta = const VerificationMeta(
    'proteinPerPortion',
  );
  @override
  late final GeneratedColumn<double> proteinPerPortion =
      GeneratedColumn<double>(
        'protein_per_portion',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _carbsPerPortionMeta = const VerificationMeta(
    'carbsPerPortion',
  );
  @override
  late final GeneratedColumn<double> carbsPerPortion = GeneratedColumn<double>(
    'carbs_per_portion',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fiberPerPortionMeta = const VerificationMeta(
    'fiberPerPortion',
  );
  @override
  late final GeneratedColumn<double> fiberPerPortion = GeneratedColumn<double>(
    'fiber_per_portion',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _costNoteMeta = const VerificationMeta(
    'costNote',
  );
  @override
  late final GeneratedColumn<String> costNote = GeneratedColumn<String>(
    'cost_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _photoUrlMeta = const VerificationMeta(
    'photoUrl',
  );
  @override
  late final GeneratedColumn<String> photoUrl = GeneratedColumn<String>(
    'photo_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagsJsonMeta = const VerificationMeta(
    'tagsJson',
  );
  @override
  late final GeneratedColumn<String> tagsJson = GeneratedColumn<String>(
    'tags_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _tweakNotesMeta = const VerificationMeta(
    'tweakNotes',
  );
  @override
  late final GeneratedColumn<String> tweakNotes = GeneratedColumn<String>(
    'tweak_notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serviceJsonMeta = const VerificationMeta(
    'serviceJson',
  );
  @override
  late final GeneratedColumn<String> serviceJson = GeneratedColumn<String>(
    'service_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    name,
    nameAr,
    mealType,
    proteinType,
    tradition,
    heat,
    difficulty,
    activeMin,
    totalMin,
    status,
    source,
    sourceUrl,
    equipment,
    summary,
    componentsJson,
    ingredientsJson,
    stepsJson,
    prepTasksJson,
    freezerJson,
    safetyJson,
    splitNote,
    carbSide,
    kcalPerPortion,
    proteinPerPortion,
    carbsPerPortion,
    fiberPerPortion,
    costNote,
    photoUrl,
    tagsJson,
    tweakNotes,
    serviceJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dishes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Dish> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('name_ar')) {
      context.handle(
        _nameArMeta,
        nameAr.isAcceptableOrUnknown(data['name_ar']!, _nameArMeta),
      );
    }
    if (data.containsKey('meal_type')) {
      context.handle(
        _mealTypeMeta,
        mealType.isAcceptableOrUnknown(data['meal_type']!, _mealTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mealTypeMeta);
    }
    if (data.containsKey('protein_type')) {
      context.handle(
        _proteinTypeMeta,
        proteinType.isAcceptableOrUnknown(
          data['protein_type']!,
          _proteinTypeMeta,
        ),
      );
    }
    if (data.containsKey('tradition')) {
      context.handle(
        _traditionMeta,
        tradition.isAcceptableOrUnknown(data['tradition']!, _traditionMeta),
      );
    }
    if (data.containsKey('heat')) {
      context.handle(
        _heatMeta,
        heat.isAcceptableOrUnknown(data['heat']!, _heatMeta),
      );
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    }
    if (data.containsKey('active_min')) {
      context.handle(
        _activeMinMeta,
        activeMin.isAcceptableOrUnknown(data['active_min']!, _activeMinMeta),
      );
    }
    if (data.containsKey('total_min')) {
      context.handle(
        _totalMinMeta,
        totalMin.isAcceptableOrUnknown(data['total_min']!, _totalMinMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    }
    if (data.containsKey('equipment')) {
      context.handle(
        _equipmentMeta,
        equipment.isAcceptableOrUnknown(data['equipment']!, _equipmentMeta),
      );
    }
    if (data.containsKey('summary')) {
      context.handle(
        _summaryMeta,
        summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta),
      );
    }
    if (data.containsKey('components_json')) {
      context.handle(
        _componentsJsonMeta,
        componentsJson.isAcceptableOrUnknown(
          data['components_json']!,
          _componentsJsonMeta,
        ),
      );
    }
    if (data.containsKey('ingredients_json')) {
      context.handle(
        _ingredientsJsonMeta,
        ingredientsJson.isAcceptableOrUnknown(
          data['ingredients_json']!,
          _ingredientsJsonMeta,
        ),
      );
    }
    if (data.containsKey('steps_json')) {
      context.handle(
        _stepsJsonMeta,
        stepsJson.isAcceptableOrUnknown(data['steps_json']!, _stepsJsonMeta),
      );
    }
    if (data.containsKey('prep_tasks_json')) {
      context.handle(
        _prepTasksJsonMeta,
        prepTasksJson.isAcceptableOrUnknown(
          data['prep_tasks_json']!,
          _prepTasksJsonMeta,
        ),
      );
    }
    if (data.containsKey('freezer_json')) {
      context.handle(
        _freezerJsonMeta,
        freezerJson.isAcceptableOrUnknown(
          data['freezer_json']!,
          _freezerJsonMeta,
        ),
      );
    }
    if (data.containsKey('safety_json')) {
      context.handle(
        _safetyJsonMeta,
        safetyJson.isAcceptableOrUnknown(data['safety_json']!, _safetyJsonMeta),
      );
    }
    if (data.containsKey('split_note')) {
      context.handle(
        _splitNoteMeta,
        splitNote.isAcceptableOrUnknown(data['split_note']!, _splitNoteMeta),
      );
    }
    if (data.containsKey('carb_side')) {
      context.handle(
        _carbSideMeta,
        carbSide.isAcceptableOrUnknown(data['carb_side']!, _carbSideMeta),
      );
    }
    if (data.containsKey('kcal_per_portion')) {
      context.handle(
        _kcalPerPortionMeta,
        kcalPerPortion.isAcceptableOrUnknown(
          data['kcal_per_portion']!,
          _kcalPerPortionMeta,
        ),
      );
    }
    if (data.containsKey('protein_per_portion')) {
      context.handle(
        _proteinPerPortionMeta,
        proteinPerPortion.isAcceptableOrUnknown(
          data['protein_per_portion']!,
          _proteinPerPortionMeta,
        ),
      );
    }
    if (data.containsKey('carbs_per_portion')) {
      context.handle(
        _carbsPerPortionMeta,
        carbsPerPortion.isAcceptableOrUnknown(
          data['carbs_per_portion']!,
          _carbsPerPortionMeta,
        ),
      );
    }
    if (data.containsKey('fiber_per_portion')) {
      context.handle(
        _fiberPerPortionMeta,
        fiberPerPortion.isAcceptableOrUnknown(
          data['fiber_per_portion']!,
          _fiberPerPortionMeta,
        ),
      );
    }
    if (data.containsKey('cost_note')) {
      context.handle(
        _costNoteMeta,
        costNote.isAcceptableOrUnknown(data['cost_note']!, _costNoteMeta),
      );
    }
    if (data.containsKey('photo_url')) {
      context.handle(
        _photoUrlMeta,
        photoUrl.isAcceptableOrUnknown(data['photo_url']!, _photoUrlMeta),
      );
    }
    if (data.containsKey('tags_json')) {
      context.handle(
        _tagsJsonMeta,
        tagsJson.isAcceptableOrUnknown(data['tags_json']!, _tagsJsonMeta),
      );
    }
    if (data.containsKey('tweak_notes')) {
      context.handle(
        _tweakNotesMeta,
        tweakNotes.isAcceptableOrUnknown(data['tweak_notes']!, _tweakNotesMeta),
      );
    }
    if (data.containsKey('service_json')) {
      context.handle(
        _serviceJsonMeta,
        serviceJson.isAcceptableOrUnknown(
          data['service_json']!,
          _serviceJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Dish map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Dish(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_ar'],
      ),
      mealType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}meal_type'],
      )!,
      proteinType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}protein_type'],
      ),
      tradition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tradition'],
      ),
      heat: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}heat'],
      )!,
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}difficulty'],
      )!,
      activeMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_min'],
      ),
      totalMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_min'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      ),
      equipment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment'],
      ),
      summary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary'],
      ),
      componentsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}components_json'],
      )!,
      ingredientsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ingredients_json'],
      )!,
      stepsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}steps_json'],
      )!,
      prepTasksJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prep_tasks_json'],
      )!,
      freezerJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}freezer_json'],
      )!,
      safetyJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}safety_json'],
      )!,
      splitNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}split_note'],
      ),
      carbSide: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}carb_side'],
      ),
      kcalPerPortion: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}kcal_per_portion'],
      ),
      proteinPerPortion: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}protein_per_portion'],
      ),
      carbsPerPortion: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}carbs_per_portion'],
      ),
      fiberPerPortion: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fiber_per_portion'],
      ),
      costNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cost_note'],
      ),
      photoUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_url'],
      ),
      tagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tags_json'],
      )!,
      tweakNotes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tweak_notes'],
      ),
      serviceJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}service_json'],
      ),
    );
  }

  @override
  $DishesTable createAlias(String alias) {
    return $DishesTable(attachedDatabase, alias);
  }
}

class Dish extends DataClass implements Insertable<Dish> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String name;
  final String? nameAr;

  /// dinner | breakfast | snack | soup | side | drink
  final String mealType;

  /// chicken | beef | lamb | fish | shrimp | seafood | eggs | legumes | dairy | mixed | veg
  final String? proteinType;

  /// e.g. Egyptian, Lebanese, Turkish, Persian, Argentinian, Peruvian,
  /// Portuguese, Korean, Japanese, Indian, Mexican, Greek, Moroccan, Other
  final String? tradition;

  /// 0 none … 3 bold
  final int heat;

  /// easy | medium | hard
  final String difficulty;
  final int? activeMin;
  final int? totalMin;

  /// want_to_try | active | keep | tweak | drop
  final String status;

  /// sprint01 | library_v5 | imported | scout | manual
  final String source;
  final String? sourceUrl;
  final String? equipment;
  final String? summary;

  /// JSON List<DishComponentRef> {role, componentId}
  final String componentsJson;

  /// JSON List<IngredientLine> for the full table (3 portions)
  final String ingredientsJson;

  /// JSON List<CookStep> {text, minutes?, timerLabel?, tempC?}
  final String stepsJson;

  /// JSON List<PrepTask> (see models.dart)
  final String prepTasksJson;

  /// JSON FreezerInfo {freezable, acidAtThaw, labelNote, keepsDaysFridge}
  final String freezerJson;

  /// JSON SafetyInfo {herTargetTempC?, note?}
  final String safetyJson;

  /// Split note, e.g. "500 g him / 250 g her"
  final String? splitNote;

  /// Measured carb side suggestion (her own / his swim days)
  final String? carbSide;

  /// Estimated per-portion (1x) nutrition, computed from ingredients.
  final double? kcalPerPortion;
  final double? proteinPerPortion;
  final double? carbsPerPortion;
  final double? fiberPerPortion;
  final String? costNote;
  final String? photoUrl;

  /// JSON List<String>
  final String tagsJson;
  final String? tweakNotes;

  /// JSON ServiceCard object (pull / fire / finish), see models.dart. Schema v2.
  final String? serviceJson;
  const Dish({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.name,
    this.nameAr,
    required this.mealType,
    this.proteinType,
    this.tradition,
    required this.heat,
    required this.difficulty,
    this.activeMin,
    this.totalMin,
    required this.status,
    required this.source,
    this.sourceUrl,
    this.equipment,
    this.summary,
    required this.componentsJson,
    required this.ingredientsJson,
    required this.stepsJson,
    required this.prepTasksJson,
    required this.freezerJson,
    required this.safetyJson,
    this.splitNote,
    this.carbSide,
    this.kcalPerPortion,
    this.proteinPerPortion,
    this.carbsPerPortion,
    this.fiberPerPortion,
    this.costNote,
    this.photoUrl,
    required this.tagsJson,
    this.tweakNotes,
    this.serviceJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || nameAr != null) {
      map['name_ar'] = Variable<String>(nameAr);
    }
    map['meal_type'] = Variable<String>(mealType);
    if (!nullToAbsent || proteinType != null) {
      map['protein_type'] = Variable<String>(proteinType);
    }
    if (!nullToAbsent || tradition != null) {
      map['tradition'] = Variable<String>(tradition);
    }
    map['heat'] = Variable<int>(heat);
    map['difficulty'] = Variable<String>(difficulty);
    if (!nullToAbsent || activeMin != null) {
      map['active_min'] = Variable<int>(activeMin);
    }
    if (!nullToAbsent || totalMin != null) {
      map['total_min'] = Variable<int>(totalMin);
    }
    map['status'] = Variable<String>(status);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || sourceUrl != null) {
      map['source_url'] = Variable<String>(sourceUrl);
    }
    if (!nullToAbsent || equipment != null) {
      map['equipment'] = Variable<String>(equipment);
    }
    if (!nullToAbsent || summary != null) {
      map['summary'] = Variable<String>(summary);
    }
    map['components_json'] = Variable<String>(componentsJson);
    map['ingredients_json'] = Variable<String>(ingredientsJson);
    map['steps_json'] = Variable<String>(stepsJson);
    map['prep_tasks_json'] = Variable<String>(prepTasksJson);
    map['freezer_json'] = Variable<String>(freezerJson);
    map['safety_json'] = Variable<String>(safetyJson);
    if (!nullToAbsent || splitNote != null) {
      map['split_note'] = Variable<String>(splitNote);
    }
    if (!nullToAbsent || carbSide != null) {
      map['carb_side'] = Variable<String>(carbSide);
    }
    if (!nullToAbsent || kcalPerPortion != null) {
      map['kcal_per_portion'] = Variable<double>(kcalPerPortion);
    }
    if (!nullToAbsent || proteinPerPortion != null) {
      map['protein_per_portion'] = Variable<double>(proteinPerPortion);
    }
    if (!nullToAbsent || carbsPerPortion != null) {
      map['carbs_per_portion'] = Variable<double>(carbsPerPortion);
    }
    if (!nullToAbsent || fiberPerPortion != null) {
      map['fiber_per_portion'] = Variable<double>(fiberPerPortion);
    }
    if (!nullToAbsent || costNote != null) {
      map['cost_note'] = Variable<String>(costNote);
    }
    if (!nullToAbsent || photoUrl != null) {
      map['photo_url'] = Variable<String>(photoUrl);
    }
    map['tags_json'] = Variable<String>(tagsJson);
    if (!nullToAbsent || tweakNotes != null) {
      map['tweak_notes'] = Variable<String>(tweakNotes);
    }
    if (!nullToAbsent || serviceJson != null) {
      map['service_json'] = Variable<String>(serviceJson);
    }
    return map;
  }

  DishesCompanion toCompanion(bool nullToAbsent) {
    return DishesCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      name: Value(name),
      nameAr: nameAr == null && nullToAbsent
          ? const Value.absent()
          : Value(nameAr),
      mealType: Value(mealType),
      proteinType: proteinType == null && nullToAbsent
          ? const Value.absent()
          : Value(proteinType),
      tradition: tradition == null && nullToAbsent
          ? const Value.absent()
          : Value(tradition),
      heat: Value(heat),
      difficulty: Value(difficulty),
      activeMin: activeMin == null && nullToAbsent
          ? const Value.absent()
          : Value(activeMin),
      totalMin: totalMin == null && nullToAbsent
          ? const Value.absent()
          : Value(totalMin),
      status: Value(status),
      source: Value(source),
      sourceUrl: sourceUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceUrl),
      equipment: equipment == null && nullToAbsent
          ? const Value.absent()
          : Value(equipment),
      summary: summary == null && nullToAbsent
          ? const Value.absent()
          : Value(summary),
      componentsJson: Value(componentsJson),
      ingredientsJson: Value(ingredientsJson),
      stepsJson: Value(stepsJson),
      prepTasksJson: Value(prepTasksJson),
      freezerJson: Value(freezerJson),
      safetyJson: Value(safetyJson),
      splitNote: splitNote == null && nullToAbsent
          ? const Value.absent()
          : Value(splitNote),
      carbSide: carbSide == null && nullToAbsent
          ? const Value.absent()
          : Value(carbSide),
      kcalPerPortion: kcalPerPortion == null && nullToAbsent
          ? const Value.absent()
          : Value(kcalPerPortion),
      proteinPerPortion: proteinPerPortion == null && nullToAbsent
          ? const Value.absent()
          : Value(proteinPerPortion),
      carbsPerPortion: carbsPerPortion == null && nullToAbsent
          ? const Value.absent()
          : Value(carbsPerPortion),
      fiberPerPortion: fiberPerPortion == null && nullToAbsent
          ? const Value.absent()
          : Value(fiberPerPortion),
      costNote: costNote == null && nullToAbsent
          ? const Value.absent()
          : Value(costNote),
      photoUrl: photoUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(photoUrl),
      tagsJson: Value(tagsJson),
      tweakNotes: tweakNotes == null && nullToAbsent
          ? const Value.absent()
          : Value(tweakNotes),
      serviceJson: serviceJson == null && nullToAbsent
          ? const Value.absent()
          : Value(serviceJson),
    );
  }

  factory Dish.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Dish(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      name: serializer.fromJson<String>(json['name']),
      nameAr: serializer.fromJson<String?>(json['nameAr']),
      mealType: serializer.fromJson<String>(json['mealType']),
      proteinType: serializer.fromJson<String?>(json['proteinType']),
      tradition: serializer.fromJson<String?>(json['tradition']),
      heat: serializer.fromJson<int>(json['heat']),
      difficulty: serializer.fromJson<String>(json['difficulty']),
      activeMin: serializer.fromJson<int?>(json['activeMin']),
      totalMin: serializer.fromJson<int?>(json['totalMin']),
      status: serializer.fromJson<String>(json['status']),
      source: serializer.fromJson<String>(json['source']),
      sourceUrl: serializer.fromJson<String?>(json['sourceUrl']),
      equipment: serializer.fromJson<String?>(json['equipment']),
      summary: serializer.fromJson<String?>(json['summary']),
      componentsJson: serializer.fromJson<String>(json['componentsJson']),
      ingredientsJson: serializer.fromJson<String>(json['ingredientsJson']),
      stepsJson: serializer.fromJson<String>(json['stepsJson']),
      prepTasksJson: serializer.fromJson<String>(json['prepTasksJson']),
      freezerJson: serializer.fromJson<String>(json['freezerJson']),
      safetyJson: serializer.fromJson<String>(json['safetyJson']),
      splitNote: serializer.fromJson<String?>(json['splitNote']),
      carbSide: serializer.fromJson<String?>(json['carbSide']),
      kcalPerPortion: serializer.fromJson<double?>(json['kcalPerPortion']),
      proteinPerPortion: serializer.fromJson<double?>(
        json['proteinPerPortion'],
      ),
      carbsPerPortion: serializer.fromJson<double?>(json['carbsPerPortion']),
      fiberPerPortion: serializer.fromJson<double?>(json['fiberPerPortion']),
      costNote: serializer.fromJson<String?>(json['costNote']),
      photoUrl: serializer.fromJson<String?>(json['photoUrl']),
      tagsJson: serializer.fromJson<String>(json['tagsJson']),
      tweakNotes: serializer.fromJson<String?>(json['tweakNotes']),
      serviceJson: serializer.fromJson<String?>(json['serviceJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'name': serializer.toJson<String>(name),
      'nameAr': serializer.toJson<String?>(nameAr),
      'mealType': serializer.toJson<String>(mealType),
      'proteinType': serializer.toJson<String?>(proteinType),
      'tradition': serializer.toJson<String?>(tradition),
      'heat': serializer.toJson<int>(heat),
      'difficulty': serializer.toJson<String>(difficulty),
      'activeMin': serializer.toJson<int?>(activeMin),
      'totalMin': serializer.toJson<int?>(totalMin),
      'status': serializer.toJson<String>(status),
      'source': serializer.toJson<String>(source),
      'sourceUrl': serializer.toJson<String?>(sourceUrl),
      'equipment': serializer.toJson<String?>(equipment),
      'summary': serializer.toJson<String?>(summary),
      'componentsJson': serializer.toJson<String>(componentsJson),
      'ingredientsJson': serializer.toJson<String>(ingredientsJson),
      'stepsJson': serializer.toJson<String>(stepsJson),
      'prepTasksJson': serializer.toJson<String>(prepTasksJson),
      'freezerJson': serializer.toJson<String>(freezerJson),
      'safetyJson': serializer.toJson<String>(safetyJson),
      'splitNote': serializer.toJson<String?>(splitNote),
      'carbSide': serializer.toJson<String?>(carbSide),
      'kcalPerPortion': serializer.toJson<double?>(kcalPerPortion),
      'proteinPerPortion': serializer.toJson<double?>(proteinPerPortion),
      'carbsPerPortion': serializer.toJson<double?>(carbsPerPortion),
      'fiberPerPortion': serializer.toJson<double?>(fiberPerPortion),
      'costNote': serializer.toJson<String?>(costNote),
      'photoUrl': serializer.toJson<String?>(photoUrl),
      'tagsJson': serializer.toJson<String>(tagsJson),
      'tweakNotes': serializer.toJson<String?>(tweakNotes),
      'serviceJson': serializer.toJson<String?>(serviceJson),
    };
  }

  Dish copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? name,
    Value<String?> nameAr = const Value.absent(),
    String? mealType,
    Value<String?> proteinType = const Value.absent(),
    Value<String?> tradition = const Value.absent(),
    int? heat,
    String? difficulty,
    Value<int?> activeMin = const Value.absent(),
    Value<int?> totalMin = const Value.absent(),
    String? status,
    String? source,
    Value<String?> sourceUrl = const Value.absent(),
    Value<String?> equipment = const Value.absent(),
    Value<String?> summary = const Value.absent(),
    String? componentsJson,
    String? ingredientsJson,
    String? stepsJson,
    String? prepTasksJson,
    String? freezerJson,
    String? safetyJson,
    Value<String?> splitNote = const Value.absent(),
    Value<String?> carbSide = const Value.absent(),
    Value<double?> kcalPerPortion = const Value.absent(),
    Value<double?> proteinPerPortion = const Value.absent(),
    Value<double?> carbsPerPortion = const Value.absent(),
    Value<double?> fiberPerPortion = const Value.absent(),
    Value<String?> costNote = const Value.absent(),
    Value<String?> photoUrl = const Value.absent(),
    String? tagsJson,
    Value<String?> tweakNotes = const Value.absent(),
    Value<String?> serviceJson = const Value.absent(),
  }) => Dish(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    name: name ?? this.name,
    nameAr: nameAr.present ? nameAr.value : this.nameAr,
    mealType: mealType ?? this.mealType,
    proteinType: proteinType.present ? proteinType.value : this.proteinType,
    tradition: tradition.present ? tradition.value : this.tradition,
    heat: heat ?? this.heat,
    difficulty: difficulty ?? this.difficulty,
    activeMin: activeMin.present ? activeMin.value : this.activeMin,
    totalMin: totalMin.present ? totalMin.value : this.totalMin,
    status: status ?? this.status,
    source: source ?? this.source,
    sourceUrl: sourceUrl.present ? sourceUrl.value : this.sourceUrl,
    equipment: equipment.present ? equipment.value : this.equipment,
    summary: summary.present ? summary.value : this.summary,
    componentsJson: componentsJson ?? this.componentsJson,
    ingredientsJson: ingredientsJson ?? this.ingredientsJson,
    stepsJson: stepsJson ?? this.stepsJson,
    prepTasksJson: prepTasksJson ?? this.prepTasksJson,
    freezerJson: freezerJson ?? this.freezerJson,
    safetyJson: safetyJson ?? this.safetyJson,
    splitNote: splitNote.present ? splitNote.value : this.splitNote,
    carbSide: carbSide.present ? carbSide.value : this.carbSide,
    kcalPerPortion: kcalPerPortion.present
        ? kcalPerPortion.value
        : this.kcalPerPortion,
    proteinPerPortion: proteinPerPortion.present
        ? proteinPerPortion.value
        : this.proteinPerPortion,
    carbsPerPortion: carbsPerPortion.present
        ? carbsPerPortion.value
        : this.carbsPerPortion,
    fiberPerPortion: fiberPerPortion.present
        ? fiberPerPortion.value
        : this.fiberPerPortion,
    costNote: costNote.present ? costNote.value : this.costNote,
    photoUrl: photoUrl.present ? photoUrl.value : this.photoUrl,
    tagsJson: tagsJson ?? this.tagsJson,
    tweakNotes: tweakNotes.present ? tweakNotes.value : this.tweakNotes,
    serviceJson: serviceJson.present ? serviceJson.value : this.serviceJson,
  );
  Dish copyWithCompanion(DishesCompanion data) {
    return Dish(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      name: data.name.present ? data.name.value : this.name,
      nameAr: data.nameAr.present ? data.nameAr.value : this.nameAr,
      mealType: data.mealType.present ? data.mealType.value : this.mealType,
      proteinType: data.proteinType.present
          ? data.proteinType.value
          : this.proteinType,
      tradition: data.tradition.present ? data.tradition.value : this.tradition,
      heat: data.heat.present ? data.heat.value : this.heat,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      activeMin: data.activeMin.present ? data.activeMin.value : this.activeMin,
      totalMin: data.totalMin.present ? data.totalMin.value : this.totalMin,
      status: data.status.present ? data.status.value : this.status,
      source: data.source.present ? data.source.value : this.source,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      equipment: data.equipment.present ? data.equipment.value : this.equipment,
      summary: data.summary.present ? data.summary.value : this.summary,
      componentsJson: data.componentsJson.present
          ? data.componentsJson.value
          : this.componentsJson,
      ingredientsJson: data.ingredientsJson.present
          ? data.ingredientsJson.value
          : this.ingredientsJson,
      stepsJson: data.stepsJson.present ? data.stepsJson.value : this.stepsJson,
      prepTasksJson: data.prepTasksJson.present
          ? data.prepTasksJson.value
          : this.prepTasksJson,
      freezerJson: data.freezerJson.present
          ? data.freezerJson.value
          : this.freezerJson,
      safetyJson: data.safetyJson.present
          ? data.safetyJson.value
          : this.safetyJson,
      splitNote: data.splitNote.present ? data.splitNote.value : this.splitNote,
      carbSide: data.carbSide.present ? data.carbSide.value : this.carbSide,
      kcalPerPortion: data.kcalPerPortion.present
          ? data.kcalPerPortion.value
          : this.kcalPerPortion,
      proteinPerPortion: data.proteinPerPortion.present
          ? data.proteinPerPortion.value
          : this.proteinPerPortion,
      carbsPerPortion: data.carbsPerPortion.present
          ? data.carbsPerPortion.value
          : this.carbsPerPortion,
      fiberPerPortion: data.fiberPerPortion.present
          ? data.fiberPerPortion.value
          : this.fiberPerPortion,
      costNote: data.costNote.present ? data.costNote.value : this.costNote,
      photoUrl: data.photoUrl.present ? data.photoUrl.value : this.photoUrl,
      tagsJson: data.tagsJson.present ? data.tagsJson.value : this.tagsJson,
      tweakNotes: data.tweakNotes.present
          ? data.tweakNotes.value
          : this.tweakNotes,
      serviceJson: data.serviceJson.present
          ? data.serviceJson.value
          : this.serviceJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Dish(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('nameAr: $nameAr, ')
          ..write('mealType: $mealType, ')
          ..write('proteinType: $proteinType, ')
          ..write('tradition: $tradition, ')
          ..write('heat: $heat, ')
          ..write('difficulty: $difficulty, ')
          ..write('activeMin: $activeMin, ')
          ..write('totalMin: $totalMin, ')
          ..write('status: $status, ')
          ..write('source: $source, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('equipment: $equipment, ')
          ..write('summary: $summary, ')
          ..write('componentsJson: $componentsJson, ')
          ..write('ingredientsJson: $ingredientsJson, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('prepTasksJson: $prepTasksJson, ')
          ..write('freezerJson: $freezerJson, ')
          ..write('safetyJson: $safetyJson, ')
          ..write('splitNote: $splitNote, ')
          ..write('carbSide: $carbSide, ')
          ..write('kcalPerPortion: $kcalPerPortion, ')
          ..write('proteinPerPortion: $proteinPerPortion, ')
          ..write('carbsPerPortion: $carbsPerPortion, ')
          ..write('fiberPerPortion: $fiberPerPortion, ')
          ..write('costNote: $costNote, ')
          ..write('photoUrl: $photoUrl, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('tweakNotes: $tweakNotes, ')
          ..write('serviceJson: $serviceJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    updatedAt,
    deleted,
    name,
    nameAr,
    mealType,
    proteinType,
    tradition,
    heat,
    difficulty,
    activeMin,
    totalMin,
    status,
    source,
    sourceUrl,
    equipment,
    summary,
    componentsJson,
    ingredientsJson,
    stepsJson,
    prepTasksJson,
    freezerJson,
    safetyJson,
    splitNote,
    carbSide,
    kcalPerPortion,
    proteinPerPortion,
    carbsPerPortion,
    fiberPerPortion,
    costNote,
    photoUrl,
    tagsJson,
    tweakNotes,
    serviceJson,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Dish &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.name == this.name &&
          other.nameAr == this.nameAr &&
          other.mealType == this.mealType &&
          other.proteinType == this.proteinType &&
          other.tradition == this.tradition &&
          other.heat == this.heat &&
          other.difficulty == this.difficulty &&
          other.activeMin == this.activeMin &&
          other.totalMin == this.totalMin &&
          other.status == this.status &&
          other.source == this.source &&
          other.sourceUrl == this.sourceUrl &&
          other.equipment == this.equipment &&
          other.summary == this.summary &&
          other.componentsJson == this.componentsJson &&
          other.ingredientsJson == this.ingredientsJson &&
          other.stepsJson == this.stepsJson &&
          other.prepTasksJson == this.prepTasksJson &&
          other.freezerJson == this.freezerJson &&
          other.safetyJson == this.safetyJson &&
          other.splitNote == this.splitNote &&
          other.carbSide == this.carbSide &&
          other.kcalPerPortion == this.kcalPerPortion &&
          other.proteinPerPortion == this.proteinPerPortion &&
          other.carbsPerPortion == this.carbsPerPortion &&
          other.fiberPerPortion == this.fiberPerPortion &&
          other.costNote == this.costNote &&
          other.photoUrl == this.photoUrl &&
          other.tagsJson == this.tagsJson &&
          other.tweakNotes == this.tweakNotes &&
          other.serviceJson == this.serviceJson);
}

class DishesCompanion extends UpdateCompanion<Dish> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> name;
  final Value<String?> nameAr;
  final Value<String> mealType;
  final Value<String?> proteinType;
  final Value<String?> tradition;
  final Value<int> heat;
  final Value<String> difficulty;
  final Value<int?> activeMin;
  final Value<int?> totalMin;
  final Value<String> status;
  final Value<String> source;
  final Value<String?> sourceUrl;
  final Value<String?> equipment;
  final Value<String?> summary;
  final Value<String> componentsJson;
  final Value<String> ingredientsJson;
  final Value<String> stepsJson;
  final Value<String> prepTasksJson;
  final Value<String> freezerJson;
  final Value<String> safetyJson;
  final Value<String?> splitNote;
  final Value<String?> carbSide;
  final Value<double?> kcalPerPortion;
  final Value<double?> proteinPerPortion;
  final Value<double?> carbsPerPortion;
  final Value<double?> fiberPerPortion;
  final Value<String?> costNote;
  final Value<String?> photoUrl;
  final Value<String> tagsJson;
  final Value<String?> tweakNotes;
  final Value<String?> serviceJson;
  final Value<int> rowid;
  const DishesCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.name = const Value.absent(),
    this.nameAr = const Value.absent(),
    this.mealType = const Value.absent(),
    this.proteinType = const Value.absent(),
    this.tradition = const Value.absent(),
    this.heat = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.activeMin = const Value.absent(),
    this.totalMin = const Value.absent(),
    this.status = const Value.absent(),
    this.source = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.equipment = const Value.absent(),
    this.summary = const Value.absent(),
    this.componentsJson = const Value.absent(),
    this.ingredientsJson = const Value.absent(),
    this.stepsJson = const Value.absent(),
    this.prepTasksJson = const Value.absent(),
    this.freezerJson = const Value.absent(),
    this.safetyJson = const Value.absent(),
    this.splitNote = const Value.absent(),
    this.carbSide = const Value.absent(),
    this.kcalPerPortion = const Value.absent(),
    this.proteinPerPortion = const Value.absent(),
    this.carbsPerPortion = const Value.absent(),
    this.fiberPerPortion = const Value.absent(),
    this.costNote = const Value.absent(),
    this.photoUrl = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.tweakNotes = const Value.absent(),
    this.serviceJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DishesCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String name,
    this.nameAr = const Value.absent(),
    required String mealType,
    this.proteinType = const Value.absent(),
    this.tradition = const Value.absent(),
    this.heat = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.activeMin = const Value.absent(),
    this.totalMin = const Value.absent(),
    this.status = const Value.absent(),
    this.source = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.equipment = const Value.absent(),
    this.summary = const Value.absent(),
    this.componentsJson = const Value.absent(),
    this.ingredientsJson = const Value.absent(),
    this.stepsJson = const Value.absent(),
    this.prepTasksJson = const Value.absent(),
    this.freezerJson = const Value.absent(),
    this.safetyJson = const Value.absent(),
    this.splitNote = const Value.absent(),
    this.carbSide = const Value.absent(),
    this.kcalPerPortion = const Value.absent(),
    this.proteinPerPortion = const Value.absent(),
    this.carbsPerPortion = const Value.absent(),
    this.fiberPerPortion = const Value.absent(),
    this.costNote = const Value.absent(),
    this.photoUrl = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.tweakNotes = const Value.absent(),
    this.serviceJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       mealType = Value(mealType);
  static Insertable<Dish> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? name,
    Expression<String>? nameAr,
    Expression<String>? mealType,
    Expression<String>? proteinType,
    Expression<String>? tradition,
    Expression<int>? heat,
    Expression<String>? difficulty,
    Expression<int>? activeMin,
    Expression<int>? totalMin,
    Expression<String>? status,
    Expression<String>? source,
    Expression<String>? sourceUrl,
    Expression<String>? equipment,
    Expression<String>? summary,
    Expression<String>? componentsJson,
    Expression<String>? ingredientsJson,
    Expression<String>? stepsJson,
    Expression<String>? prepTasksJson,
    Expression<String>? freezerJson,
    Expression<String>? safetyJson,
    Expression<String>? splitNote,
    Expression<String>? carbSide,
    Expression<double>? kcalPerPortion,
    Expression<double>? proteinPerPortion,
    Expression<double>? carbsPerPortion,
    Expression<double>? fiberPerPortion,
    Expression<String>? costNote,
    Expression<String>? photoUrl,
    Expression<String>? tagsJson,
    Expression<String>? tweakNotes,
    Expression<String>? serviceJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (name != null) 'name': name,
      if (nameAr != null) 'name_ar': nameAr,
      if (mealType != null) 'meal_type': mealType,
      if (proteinType != null) 'protein_type': proteinType,
      if (tradition != null) 'tradition': tradition,
      if (heat != null) 'heat': heat,
      if (difficulty != null) 'difficulty': difficulty,
      if (activeMin != null) 'active_min': activeMin,
      if (totalMin != null) 'total_min': totalMin,
      if (status != null) 'status': status,
      if (source != null) 'source': source,
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (equipment != null) 'equipment': equipment,
      if (summary != null) 'summary': summary,
      if (componentsJson != null) 'components_json': componentsJson,
      if (ingredientsJson != null) 'ingredients_json': ingredientsJson,
      if (stepsJson != null) 'steps_json': stepsJson,
      if (prepTasksJson != null) 'prep_tasks_json': prepTasksJson,
      if (freezerJson != null) 'freezer_json': freezerJson,
      if (safetyJson != null) 'safety_json': safetyJson,
      if (splitNote != null) 'split_note': splitNote,
      if (carbSide != null) 'carb_side': carbSide,
      if (kcalPerPortion != null) 'kcal_per_portion': kcalPerPortion,
      if (proteinPerPortion != null) 'protein_per_portion': proteinPerPortion,
      if (carbsPerPortion != null) 'carbs_per_portion': carbsPerPortion,
      if (fiberPerPortion != null) 'fiber_per_portion': fiberPerPortion,
      if (costNote != null) 'cost_note': costNote,
      if (photoUrl != null) 'photo_url': photoUrl,
      if (tagsJson != null) 'tags_json': tagsJson,
      if (tweakNotes != null) 'tweak_notes': tweakNotes,
      if (serviceJson != null) 'service_json': serviceJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DishesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? name,
    Value<String?>? nameAr,
    Value<String>? mealType,
    Value<String?>? proteinType,
    Value<String?>? tradition,
    Value<int>? heat,
    Value<String>? difficulty,
    Value<int?>? activeMin,
    Value<int?>? totalMin,
    Value<String>? status,
    Value<String>? source,
    Value<String?>? sourceUrl,
    Value<String?>? equipment,
    Value<String?>? summary,
    Value<String>? componentsJson,
    Value<String>? ingredientsJson,
    Value<String>? stepsJson,
    Value<String>? prepTasksJson,
    Value<String>? freezerJson,
    Value<String>? safetyJson,
    Value<String?>? splitNote,
    Value<String?>? carbSide,
    Value<double?>? kcalPerPortion,
    Value<double?>? proteinPerPortion,
    Value<double?>? carbsPerPortion,
    Value<double?>? fiberPerPortion,
    Value<String?>? costNote,
    Value<String?>? photoUrl,
    Value<String>? tagsJson,
    Value<String?>? tweakNotes,
    Value<String?>? serviceJson,
    Value<int>? rowid,
  }) {
    return DishesCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      name: name ?? this.name,
      nameAr: nameAr ?? this.nameAr,
      mealType: mealType ?? this.mealType,
      proteinType: proteinType ?? this.proteinType,
      tradition: tradition ?? this.tradition,
      heat: heat ?? this.heat,
      difficulty: difficulty ?? this.difficulty,
      activeMin: activeMin ?? this.activeMin,
      totalMin: totalMin ?? this.totalMin,
      status: status ?? this.status,
      source: source ?? this.source,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      equipment: equipment ?? this.equipment,
      summary: summary ?? this.summary,
      componentsJson: componentsJson ?? this.componentsJson,
      ingredientsJson: ingredientsJson ?? this.ingredientsJson,
      stepsJson: stepsJson ?? this.stepsJson,
      prepTasksJson: prepTasksJson ?? this.prepTasksJson,
      freezerJson: freezerJson ?? this.freezerJson,
      safetyJson: safetyJson ?? this.safetyJson,
      splitNote: splitNote ?? this.splitNote,
      carbSide: carbSide ?? this.carbSide,
      kcalPerPortion: kcalPerPortion ?? this.kcalPerPortion,
      proteinPerPortion: proteinPerPortion ?? this.proteinPerPortion,
      carbsPerPortion: carbsPerPortion ?? this.carbsPerPortion,
      fiberPerPortion: fiberPerPortion ?? this.fiberPerPortion,
      costNote: costNote ?? this.costNote,
      photoUrl: photoUrl ?? this.photoUrl,
      tagsJson: tagsJson ?? this.tagsJson,
      tweakNotes: tweakNotes ?? this.tweakNotes,
      serviceJson: serviceJson ?? this.serviceJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nameAr.present) {
      map['name_ar'] = Variable<String>(nameAr.value);
    }
    if (mealType.present) {
      map['meal_type'] = Variable<String>(mealType.value);
    }
    if (proteinType.present) {
      map['protein_type'] = Variable<String>(proteinType.value);
    }
    if (tradition.present) {
      map['tradition'] = Variable<String>(tradition.value);
    }
    if (heat.present) {
      map['heat'] = Variable<int>(heat.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<String>(difficulty.value);
    }
    if (activeMin.present) {
      map['active_min'] = Variable<int>(activeMin.value);
    }
    if (totalMin.present) {
      map['total_min'] = Variable<int>(totalMin.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (equipment.present) {
      map['equipment'] = Variable<String>(equipment.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (componentsJson.present) {
      map['components_json'] = Variable<String>(componentsJson.value);
    }
    if (ingredientsJson.present) {
      map['ingredients_json'] = Variable<String>(ingredientsJson.value);
    }
    if (stepsJson.present) {
      map['steps_json'] = Variable<String>(stepsJson.value);
    }
    if (prepTasksJson.present) {
      map['prep_tasks_json'] = Variable<String>(prepTasksJson.value);
    }
    if (freezerJson.present) {
      map['freezer_json'] = Variable<String>(freezerJson.value);
    }
    if (safetyJson.present) {
      map['safety_json'] = Variable<String>(safetyJson.value);
    }
    if (splitNote.present) {
      map['split_note'] = Variable<String>(splitNote.value);
    }
    if (carbSide.present) {
      map['carb_side'] = Variable<String>(carbSide.value);
    }
    if (kcalPerPortion.present) {
      map['kcal_per_portion'] = Variable<double>(kcalPerPortion.value);
    }
    if (proteinPerPortion.present) {
      map['protein_per_portion'] = Variable<double>(proteinPerPortion.value);
    }
    if (carbsPerPortion.present) {
      map['carbs_per_portion'] = Variable<double>(carbsPerPortion.value);
    }
    if (fiberPerPortion.present) {
      map['fiber_per_portion'] = Variable<double>(fiberPerPortion.value);
    }
    if (costNote.present) {
      map['cost_note'] = Variable<String>(costNote.value);
    }
    if (photoUrl.present) {
      map['photo_url'] = Variable<String>(photoUrl.value);
    }
    if (tagsJson.present) {
      map['tags_json'] = Variable<String>(tagsJson.value);
    }
    if (tweakNotes.present) {
      map['tweak_notes'] = Variable<String>(tweakNotes.value);
    }
    if (serviceJson.present) {
      map['service_json'] = Variable<String>(serviceJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DishesCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('nameAr: $nameAr, ')
          ..write('mealType: $mealType, ')
          ..write('proteinType: $proteinType, ')
          ..write('tradition: $tradition, ')
          ..write('heat: $heat, ')
          ..write('difficulty: $difficulty, ')
          ..write('activeMin: $activeMin, ')
          ..write('totalMin: $totalMin, ')
          ..write('status: $status, ')
          ..write('source: $source, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('equipment: $equipment, ')
          ..write('summary: $summary, ')
          ..write('componentsJson: $componentsJson, ')
          ..write('ingredientsJson: $ingredientsJson, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('prepTasksJson: $prepTasksJson, ')
          ..write('freezerJson: $freezerJson, ')
          ..write('safetyJson: $safetyJson, ')
          ..write('splitNote: $splitNote, ')
          ..write('carbSide: $carbSide, ')
          ..write('kcalPerPortion: $kcalPerPortion, ')
          ..write('proteinPerPortion: $proteinPerPortion, ')
          ..write('carbsPerPortion: $carbsPerPortion, ')
          ..write('fiberPerPortion: $fiberPerPortion, ')
          ..write('costNote: $costNote, ')
          ..write('photoUrl: $photoUrl, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('tweakNotes: $tweakNotes, ')
          ..write('serviceJson: $serviceJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlanEntriesTable extends PlanEntries
    with TableInfo<$PlanEntriesTable, PlanEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlanEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _slotMeta = const VerificationMeta('slot');
  @override
  late final GeneratedColumn<String> slot = GeneratedColumn<String>(
    'slot',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dishIdMeta = const VerificationMeta('dishId');
  @override
  late final GeneratedColumn<String> dishId = GeneratedColumn<String>(
    'dish_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _freeTextMeta = const VerificationMeta(
    'freeText',
  );
  @override
  late final GeneratedColumn<String> freeText = GeneratedColumn<String>(
    'free_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbDayMeta = const VerificationMeta(
    'carbDay',
  );
  @override
  late final GeneratedColumn<bool> carbDay = GeneratedColumn<bool>(
    'carb_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("carb_day" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('planned'),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    day,
    slot,
    dishId,
    freeText,
    carbDay,
    status,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plan_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlanEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('slot')) {
      context.handle(
        _slotMeta,
        slot.isAcceptableOrUnknown(data['slot']!, _slotMeta),
      );
    } else if (isInserting) {
      context.missing(_slotMeta);
    }
    if (data.containsKey('dish_id')) {
      context.handle(
        _dishIdMeta,
        dishId.isAcceptableOrUnknown(data['dish_id']!, _dishIdMeta),
      );
    }
    if (data.containsKey('free_text')) {
      context.handle(
        _freeTextMeta,
        freeText.isAcceptableOrUnknown(data['free_text']!, _freeTextMeta),
      );
    }
    if (data.containsKey('carb_day')) {
      context.handle(
        _carbDayMeta,
        carbDay.isAcceptableOrUnknown(data['carb_day']!, _carbDayMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlanEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlanEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      slot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}slot'],
      )!,
      dishId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dish_id'],
      ),
      freeText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}free_text'],
      ),
      carbDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}carb_day'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $PlanEntriesTable createAlias(String alias) {
    return $PlanEntriesTable(attachedDatabase, alias);
  }
}

class PlanEntry extends DataClass implements Insertable<PlanEntry> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final DateTime day;

  /// breakfast | lunch | dinner | snack
  final String slot;
  final String? dishId;
  final String? freeText;

  /// Measured carb side planned (swim/training day)
  final bool carbDay;

  /// planned | cooked | skipped | eaten_out
  final String status;
  final String? note;
  const PlanEntry({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.day,
    required this.slot,
    this.dishId,
    this.freeText,
    required this.carbDay,
    required this.status,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['day'] = Variable<DateTime>(day);
    map['slot'] = Variable<String>(slot);
    if (!nullToAbsent || dishId != null) {
      map['dish_id'] = Variable<String>(dishId);
    }
    if (!nullToAbsent || freeText != null) {
      map['free_text'] = Variable<String>(freeText);
    }
    map['carb_day'] = Variable<bool>(carbDay);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  PlanEntriesCompanion toCompanion(bool nullToAbsent) {
    return PlanEntriesCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      day: Value(day),
      slot: Value(slot),
      dishId: dishId == null && nullToAbsent
          ? const Value.absent()
          : Value(dishId),
      freeText: freeText == null && nullToAbsent
          ? const Value.absent()
          : Value(freeText),
      carbDay: Value(carbDay),
      status: Value(status),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory PlanEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlanEntry(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      day: serializer.fromJson<DateTime>(json['day']),
      slot: serializer.fromJson<String>(json['slot']),
      dishId: serializer.fromJson<String?>(json['dishId']),
      freeText: serializer.fromJson<String?>(json['freeText']),
      carbDay: serializer.fromJson<bool>(json['carbDay']),
      status: serializer.fromJson<String>(json['status']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'day': serializer.toJson<DateTime>(day),
      'slot': serializer.toJson<String>(slot),
      'dishId': serializer.toJson<String?>(dishId),
      'freeText': serializer.toJson<String?>(freeText),
      'carbDay': serializer.toJson<bool>(carbDay),
      'status': serializer.toJson<String>(status),
      'note': serializer.toJson<String?>(note),
    };
  }

  PlanEntry copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    DateTime? day,
    String? slot,
    Value<String?> dishId = const Value.absent(),
    Value<String?> freeText = const Value.absent(),
    bool? carbDay,
    String? status,
    Value<String?> note = const Value.absent(),
  }) => PlanEntry(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    day: day ?? this.day,
    slot: slot ?? this.slot,
    dishId: dishId.present ? dishId.value : this.dishId,
    freeText: freeText.present ? freeText.value : this.freeText,
    carbDay: carbDay ?? this.carbDay,
    status: status ?? this.status,
    note: note.present ? note.value : this.note,
  );
  PlanEntry copyWithCompanion(PlanEntriesCompanion data) {
    return PlanEntry(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      day: data.day.present ? data.day.value : this.day,
      slot: data.slot.present ? data.slot.value : this.slot,
      dishId: data.dishId.present ? data.dishId.value : this.dishId,
      freeText: data.freeText.present ? data.freeText.value : this.freeText,
      carbDay: data.carbDay.present ? data.carbDay.value : this.carbDay,
      status: data.status.present ? data.status.value : this.status,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlanEntry(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('day: $day, ')
          ..write('slot: $slot, ')
          ..write('dishId: $dishId, ')
          ..write('freeText: $freeText, ')
          ..write('carbDay: $carbDay, ')
          ..write('status: $status, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    day,
    slot,
    dishId,
    freeText,
    carbDay,
    status,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlanEntry &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.day == this.day &&
          other.slot == this.slot &&
          other.dishId == this.dishId &&
          other.freeText == this.freeText &&
          other.carbDay == this.carbDay &&
          other.status == this.status &&
          other.note == this.note);
}

class PlanEntriesCompanion extends UpdateCompanion<PlanEntry> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<DateTime> day;
  final Value<String> slot;
  final Value<String?> dishId;
  final Value<String?> freeText;
  final Value<bool> carbDay;
  final Value<String> status;
  final Value<String?> note;
  final Value<int> rowid;
  const PlanEntriesCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.day = const Value.absent(),
    this.slot = const Value.absent(),
    this.dishId = const Value.absent(),
    this.freeText = const Value.absent(),
    this.carbDay = const Value.absent(),
    this.status = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlanEntriesCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required DateTime day,
    required String slot,
    this.dishId = const Value.absent(),
    this.freeText = const Value.absent(),
    this.carbDay = const Value.absent(),
    this.status = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       day = Value(day),
       slot = Value(slot);
  static Insertable<PlanEntry> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<DateTime>? day,
    Expression<String>? slot,
    Expression<String>? dishId,
    Expression<String>? freeText,
    Expression<bool>? carbDay,
    Expression<String>? status,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (day != null) 'day': day,
      if (slot != null) 'slot': slot,
      if (dishId != null) 'dish_id': dishId,
      if (freeText != null) 'free_text': freeText,
      if (carbDay != null) 'carb_day': carbDay,
      if (status != null) 'status': status,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlanEntriesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<DateTime>? day,
    Value<String>? slot,
    Value<String?>? dishId,
    Value<String?>? freeText,
    Value<bool>? carbDay,
    Value<String>? status,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return PlanEntriesCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      day: day ?? this.day,
      slot: slot ?? this.slot,
      dishId: dishId ?? this.dishId,
      freeText: freeText ?? this.freeText,
      carbDay: carbDay ?? this.carbDay,
      status: status ?? this.status,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (slot.present) {
      map['slot'] = Variable<String>(slot.value);
    }
    if (dishId.present) {
      map['dish_id'] = Variable<String>(dishId.value);
    }
    if (freeText.present) {
      map['free_text'] = Variable<String>(freeText.value);
    }
    if (carbDay.present) {
      map['carb_day'] = Variable<bool>(carbDay.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlanEntriesCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('day: $day, ')
          ..write('slot: $slot, ')
          ..write('dishId: $dishId, ')
          ..write('freeText: $freeText, ')
          ..write('carbDay: $carbDay, ')
          ..write('status: $status, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ShoppingItemsTable extends ShoppingItems
    with TableInfo<$ShoppingItemsTable, ShoppingItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShoppingItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _weekStartMeta = const VerificationMeta(
    'weekStart',
  );
  @override
  late final GeneratedColumn<DateTime> weekStart = GeneratedColumn<DateTime>(
    'week_start',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ingredientIdMeta = const VerificationMeta(
    'ingredientId',
  );
  @override
  late final GeneratedColumn<String> ingredientId = GeneratedColumn<String>(
    'ingredient_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qtyMeta = const VerificationMeta('qty');
  @override
  late final GeneratedColumn<double> qty = GeneratedColumn<double>(
    'qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _shopMeta = const VerificationMeta('shop');
  @override
  late final GeneratedColumn<String> shop = GeneratedColumn<String>(
    'shop',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checkedMeta = const VerificationMeta(
    'checked',
  );
  @override
  late final GeneratedColumn<bool> checked = GeneratedColumn<bool>(
    'checked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("checked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _manualMeta = const VerificationMeta('manual');
  @override
  late final GeneratedColumn<bool> manual = GeneratedColumn<bool>(
    'manual',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("manual" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _priceEgpMeta = const VerificationMeta(
    'priceEgp',
  );
  @override
  late final GeneratedColumn<double> priceEgp = GeneratedColumn<double>(
    'price_egp',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    weekStart,
    ingredientId,
    name,
    qty,
    unit,
    shop,
    checked,
    manual,
    priceEgp,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shopping_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShoppingItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('week_start')) {
      context.handle(
        _weekStartMeta,
        weekStart.isAcceptableOrUnknown(data['week_start']!, _weekStartMeta),
      );
    } else if (isInserting) {
      context.missing(_weekStartMeta);
    }
    if (data.containsKey('ingredient_id')) {
      context.handle(
        _ingredientIdMeta,
        ingredientId.isAcceptableOrUnknown(
          data['ingredient_id']!,
          _ingredientIdMeta,
        ),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('qty')) {
      context.handle(
        _qtyMeta,
        qty.isAcceptableOrUnknown(data['qty']!, _qtyMeta),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('shop')) {
      context.handle(
        _shopMeta,
        shop.isAcceptableOrUnknown(data['shop']!, _shopMeta),
      );
    } else if (isInserting) {
      context.missing(_shopMeta);
    }
    if (data.containsKey('checked')) {
      context.handle(
        _checkedMeta,
        checked.isAcceptableOrUnknown(data['checked']!, _checkedMeta),
      );
    }
    if (data.containsKey('manual')) {
      context.handle(
        _manualMeta,
        manual.isAcceptableOrUnknown(data['manual']!, _manualMeta),
      );
    }
    if (data.containsKey('price_egp')) {
      context.handle(
        _priceEgpMeta,
        priceEgp.isAcceptableOrUnknown(data['price_egp']!, _priceEgpMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ShoppingItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShoppingItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      weekStart: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}week_start'],
      )!,
      ingredientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ingredient_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      qty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qty'],
      ),
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      ),
      shop: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shop'],
      )!,
      checked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}checked'],
      )!,
      manual: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}manual'],
      )!,
      priceEgp: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price_egp'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $ShoppingItemsTable createAlias(String alias) {
    return $ShoppingItemsTable(attachedDatabase, alias);
  }
}

class ShoppingItem extends DataClass implements Insertable<ShoppingItem> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;

  /// Monday... no: the Friday that starts the prep week (date 00:00)
  final DateTime weekStart;
  final String? ingredientId;
  final String name;
  final double? qty;
  final String? unit;

  /// butcher | chicken_shop | fish_shop | grocery
  final String shop;
  final bool checked;
  final bool manual;
  final double? priceEgp;
  final String? note;
  const ShoppingItem({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.weekStart,
    this.ingredientId,
    required this.name,
    this.qty,
    this.unit,
    required this.shop,
    required this.checked,
    required this.manual,
    this.priceEgp,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['week_start'] = Variable<DateTime>(weekStart);
    if (!nullToAbsent || ingredientId != null) {
      map['ingredient_id'] = Variable<String>(ingredientId);
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || qty != null) {
      map['qty'] = Variable<double>(qty);
    }
    if (!nullToAbsent || unit != null) {
      map['unit'] = Variable<String>(unit);
    }
    map['shop'] = Variable<String>(shop);
    map['checked'] = Variable<bool>(checked);
    map['manual'] = Variable<bool>(manual);
    if (!nullToAbsent || priceEgp != null) {
      map['price_egp'] = Variable<double>(priceEgp);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  ShoppingItemsCompanion toCompanion(bool nullToAbsent) {
    return ShoppingItemsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      weekStart: Value(weekStart),
      ingredientId: ingredientId == null && nullToAbsent
          ? const Value.absent()
          : Value(ingredientId),
      name: Value(name),
      qty: qty == null && nullToAbsent ? const Value.absent() : Value(qty),
      unit: unit == null && nullToAbsent ? const Value.absent() : Value(unit),
      shop: Value(shop),
      checked: Value(checked),
      manual: Value(manual),
      priceEgp: priceEgp == null && nullToAbsent
          ? const Value.absent()
          : Value(priceEgp),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory ShoppingItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShoppingItem(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      weekStart: serializer.fromJson<DateTime>(json['weekStart']),
      ingredientId: serializer.fromJson<String?>(json['ingredientId']),
      name: serializer.fromJson<String>(json['name']),
      qty: serializer.fromJson<double?>(json['qty']),
      unit: serializer.fromJson<String?>(json['unit']),
      shop: serializer.fromJson<String>(json['shop']),
      checked: serializer.fromJson<bool>(json['checked']),
      manual: serializer.fromJson<bool>(json['manual']),
      priceEgp: serializer.fromJson<double?>(json['priceEgp']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'weekStart': serializer.toJson<DateTime>(weekStart),
      'ingredientId': serializer.toJson<String?>(ingredientId),
      'name': serializer.toJson<String>(name),
      'qty': serializer.toJson<double?>(qty),
      'unit': serializer.toJson<String?>(unit),
      'shop': serializer.toJson<String>(shop),
      'checked': serializer.toJson<bool>(checked),
      'manual': serializer.toJson<bool>(manual),
      'priceEgp': serializer.toJson<double?>(priceEgp),
      'note': serializer.toJson<String?>(note),
    };
  }

  ShoppingItem copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    DateTime? weekStart,
    Value<String?> ingredientId = const Value.absent(),
    String? name,
    Value<double?> qty = const Value.absent(),
    Value<String?> unit = const Value.absent(),
    String? shop,
    bool? checked,
    bool? manual,
    Value<double?> priceEgp = const Value.absent(),
    Value<String?> note = const Value.absent(),
  }) => ShoppingItem(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    weekStart: weekStart ?? this.weekStart,
    ingredientId: ingredientId.present ? ingredientId.value : this.ingredientId,
    name: name ?? this.name,
    qty: qty.present ? qty.value : this.qty,
    unit: unit.present ? unit.value : this.unit,
    shop: shop ?? this.shop,
    checked: checked ?? this.checked,
    manual: manual ?? this.manual,
    priceEgp: priceEgp.present ? priceEgp.value : this.priceEgp,
    note: note.present ? note.value : this.note,
  );
  ShoppingItem copyWithCompanion(ShoppingItemsCompanion data) {
    return ShoppingItem(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      weekStart: data.weekStart.present ? data.weekStart.value : this.weekStart,
      ingredientId: data.ingredientId.present
          ? data.ingredientId.value
          : this.ingredientId,
      name: data.name.present ? data.name.value : this.name,
      qty: data.qty.present ? data.qty.value : this.qty,
      unit: data.unit.present ? data.unit.value : this.unit,
      shop: data.shop.present ? data.shop.value : this.shop,
      checked: data.checked.present ? data.checked.value : this.checked,
      manual: data.manual.present ? data.manual.value : this.manual,
      priceEgp: data.priceEgp.present ? data.priceEgp.value : this.priceEgp,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShoppingItem(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('weekStart: $weekStart, ')
          ..write('ingredientId: $ingredientId, ')
          ..write('name: $name, ')
          ..write('qty: $qty, ')
          ..write('unit: $unit, ')
          ..write('shop: $shop, ')
          ..write('checked: $checked, ')
          ..write('manual: $manual, ')
          ..write('priceEgp: $priceEgp, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    weekStart,
    ingredientId,
    name,
    qty,
    unit,
    shop,
    checked,
    manual,
    priceEgp,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShoppingItem &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.weekStart == this.weekStart &&
          other.ingredientId == this.ingredientId &&
          other.name == this.name &&
          other.qty == this.qty &&
          other.unit == this.unit &&
          other.shop == this.shop &&
          other.checked == this.checked &&
          other.manual == this.manual &&
          other.priceEgp == this.priceEgp &&
          other.note == this.note);
}

class ShoppingItemsCompanion extends UpdateCompanion<ShoppingItem> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<DateTime> weekStart;
  final Value<String?> ingredientId;
  final Value<String> name;
  final Value<double?> qty;
  final Value<String?> unit;
  final Value<String> shop;
  final Value<bool> checked;
  final Value<bool> manual;
  final Value<double?> priceEgp;
  final Value<String?> note;
  final Value<int> rowid;
  const ShoppingItemsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.weekStart = const Value.absent(),
    this.ingredientId = const Value.absent(),
    this.name = const Value.absent(),
    this.qty = const Value.absent(),
    this.unit = const Value.absent(),
    this.shop = const Value.absent(),
    this.checked = const Value.absent(),
    this.manual = const Value.absent(),
    this.priceEgp = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ShoppingItemsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required DateTime weekStart,
    this.ingredientId = const Value.absent(),
    required String name,
    this.qty = const Value.absent(),
    this.unit = const Value.absent(),
    required String shop,
    this.checked = const Value.absent(),
    this.manual = const Value.absent(),
    this.priceEgp = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       weekStart = Value(weekStart),
       name = Value(name),
       shop = Value(shop);
  static Insertable<ShoppingItem> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<DateTime>? weekStart,
    Expression<String>? ingredientId,
    Expression<String>? name,
    Expression<double>? qty,
    Expression<String>? unit,
    Expression<String>? shop,
    Expression<bool>? checked,
    Expression<bool>? manual,
    Expression<double>? priceEgp,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (weekStart != null) 'week_start': weekStart,
      if (ingredientId != null) 'ingredient_id': ingredientId,
      if (name != null) 'name': name,
      if (qty != null) 'qty': qty,
      if (unit != null) 'unit': unit,
      if (shop != null) 'shop': shop,
      if (checked != null) 'checked': checked,
      if (manual != null) 'manual': manual,
      if (priceEgp != null) 'price_egp': priceEgp,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ShoppingItemsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<DateTime>? weekStart,
    Value<String?>? ingredientId,
    Value<String>? name,
    Value<double?>? qty,
    Value<String?>? unit,
    Value<String>? shop,
    Value<bool>? checked,
    Value<bool>? manual,
    Value<double?>? priceEgp,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return ShoppingItemsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      weekStart: weekStart ?? this.weekStart,
      ingredientId: ingredientId ?? this.ingredientId,
      name: name ?? this.name,
      qty: qty ?? this.qty,
      unit: unit ?? this.unit,
      shop: shop ?? this.shop,
      checked: checked ?? this.checked,
      manual: manual ?? this.manual,
      priceEgp: priceEgp ?? this.priceEgp,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (weekStart.present) {
      map['week_start'] = Variable<DateTime>(weekStart.value);
    }
    if (ingredientId.present) {
      map['ingredient_id'] = Variable<String>(ingredientId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (qty.present) {
      map['qty'] = Variable<double>(qty.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (shop.present) {
      map['shop'] = Variable<String>(shop.value);
    }
    if (checked.present) {
      map['checked'] = Variable<bool>(checked.value);
    }
    if (manual.present) {
      map['manual'] = Variable<bool>(manual.value);
    }
    if (priceEgp.present) {
      map['price_egp'] = Variable<double>(priceEgp.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShoppingItemsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('weekStart: $weekStart, ')
          ..write('ingredientId: $ingredientId, ')
          ..write('name: $name, ')
          ..write('qty: $qty, ')
          ..write('unit: $unit, ')
          ..write('shop: $shop, ')
          ..write('checked: $checked, ')
          ..write('manual: $manual, ')
          ..write('priceEgp: $priceEgp, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PantryStocksTable extends PantryStocks
    with TableInfo<$PantryStocksTable, PantryStock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PantryStocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ingredientIdMeta = const VerificationMeta(
    'ingredientId',
  );
  @override
  late final GeneratedColumn<String> ingredientId = GeneratedColumn<String>(
    'ingredient_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qtyMeta = const VerificationMeta('qty');
  @override
  late final GeneratedColumn<double> qty = GeneratedColumn<double>(
    'qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _useByMeta = const VerificationMeta('useBy');
  @override
  late final GeneratedColumn<DateTime> useBy = GeneratedColumn<DateTime>(
    'use_by',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    ingredientId,
    name,
    location,
    qty,
    unit,
    useBy,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pantry_stocks';
  @override
  VerificationContext validateIntegrity(
    Insertable<PantryStock> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('ingredient_id')) {
      context.handle(
        _ingredientIdMeta,
        ingredientId.isAcceptableOrUnknown(
          data['ingredient_id']!,
          _ingredientIdMeta,
        ),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    } else if (isInserting) {
      context.missing(_locationMeta);
    }
    if (data.containsKey('qty')) {
      context.handle(
        _qtyMeta,
        qty.isAcceptableOrUnknown(data['qty']!, _qtyMeta),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('use_by')) {
      context.handle(
        _useByMeta,
        useBy.isAcceptableOrUnknown(data['use_by']!, _useByMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PantryStock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PantryStock(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      ingredientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ingredient_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      )!,
      qty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qty'],
      ),
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      ),
      useBy: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}use_by'],
      ),
    );
  }

  @override
  $PantryStocksTable createAlias(String alias) {
    return $PantryStocksTable(attachedDatabase, alias);
  }
}

class PantryStock extends DataClass implements Insertable<PantryStock> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String? ingredientId;
  final String name;

  /// pantry | fridge | freezer
  final String location;
  final double? qty;
  final String? unit;
  final DateTime? useBy;
  const PantryStock({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    this.ingredientId,
    required this.name,
    required this.location,
    this.qty,
    this.unit,
    this.useBy,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    if (!nullToAbsent || ingredientId != null) {
      map['ingredient_id'] = Variable<String>(ingredientId);
    }
    map['name'] = Variable<String>(name);
    map['location'] = Variable<String>(location);
    if (!nullToAbsent || qty != null) {
      map['qty'] = Variable<double>(qty);
    }
    if (!nullToAbsent || unit != null) {
      map['unit'] = Variable<String>(unit);
    }
    if (!nullToAbsent || useBy != null) {
      map['use_by'] = Variable<DateTime>(useBy);
    }
    return map;
  }

  PantryStocksCompanion toCompanion(bool nullToAbsent) {
    return PantryStocksCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      ingredientId: ingredientId == null && nullToAbsent
          ? const Value.absent()
          : Value(ingredientId),
      name: Value(name),
      location: Value(location),
      qty: qty == null && nullToAbsent ? const Value.absent() : Value(qty),
      unit: unit == null && nullToAbsent ? const Value.absent() : Value(unit),
      useBy: useBy == null && nullToAbsent
          ? const Value.absent()
          : Value(useBy),
    );
  }

  factory PantryStock.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PantryStock(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      ingredientId: serializer.fromJson<String?>(json['ingredientId']),
      name: serializer.fromJson<String>(json['name']),
      location: serializer.fromJson<String>(json['location']),
      qty: serializer.fromJson<double?>(json['qty']),
      unit: serializer.fromJson<String?>(json['unit']),
      useBy: serializer.fromJson<DateTime?>(json['useBy']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'ingredientId': serializer.toJson<String?>(ingredientId),
      'name': serializer.toJson<String>(name),
      'location': serializer.toJson<String>(location),
      'qty': serializer.toJson<double?>(qty),
      'unit': serializer.toJson<String?>(unit),
      'useBy': serializer.toJson<DateTime?>(useBy),
    };
  }

  PantryStock copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    Value<String?> ingredientId = const Value.absent(),
    String? name,
    String? location,
    Value<double?> qty = const Value.absent(),
    Value<String?> unit = const Value.absent(),
    Value<DateTime?> useBy = const Value.absent(),
  }) => PantryStock(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    ingredientId: ingredientId.present ? ingredientId.value : this.ingredientId,
    name: name ?? this.name,
    location: location ?? this.location,
    qty: qty.present ? qty.value : this.qty,
    unit: unit.present ? unit.value : this.unit,
    useBy: useBy.present ? useBy.value : this.useBy,
  );
  PantryStock copyWithCompanion(PantryStocksCompanion data) {
    return PantryStock(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      ingredientId: data.ingredientId.present
          ? data.ingredientId.value
          : this.ingredientId,
      name: data.name.present ? data.name.value : this.name,
      location: data.location.present ? data.location.value : this.location,
      qty: data.qty.present ? data.qty.value : this.qty,
      unit: data.unit.present ? data.unit.value : this.unit,
      useBy: data.useBy.present ? data.useBy.value : this.useBy,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PantryStock(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('ingredientId: $ingredientId, ')
          ..write('name: $name, ')
          ..write('location: $location, ')
          ..write('qty: $qty, ')
          ..write('unit: $unit, ')
          ..write('useBy: $useBy')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    ingredientId,
    name,
    location,
    qty,
    unit,
    useBy,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PantryStock &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.ingredientId == this.ingredientId &&
          other.name == this.name &&
          other.location == this.location &&
          other.qty == this.qty &&
          other.unit == this.unit &&
          other.useBy == this.useBy);
}

class PantryStocksCompanion extends UpdateCompanion<PantryStock> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String?> ingredientId;
  final Value<String> name;
  final Value<String> location;
  final Value<double?> qty;
  final Value<String?> unit;
  final Value<DateTime?> useBy;
  final Value<int> rowid;
  const PantryStocksCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.ingredientId = const Value.absent(),
    this.name = const Value.absent(),
    this.location = const Value.absent(),
    this.qty = const Value.absent(),
    this.unit = const Value.absent(),
    this.useBy = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PantryStocksCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.ingredientId = const Value.absent(),
    required String name,
    required String location,
    this.qty = const Value.absent(),
    this.unit = const Value.absent(),
    this.useBy = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       location = Value(location);
  static Insertable<PantryStock> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? ingredientId,
    Expression<String>? name,
    Expression<String>? location,
    Expression<double>? qty,
    Expression<String>? unit,
    Expression<DateTime>? useBy,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (ingredientId != null) 'ingredient_id': ingredientId,
      if (name != null) 'name': name,
      if (location != null) 'location': location,
      if (qty != null) 'qty': qty,
      if (unit != null) 'unit': unit,
      if (useBy != null) 'use_by': useBy,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PantryStocksCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String?>? ingredientId,
    Value<String>? name,
    Value<String>? location,
    Value<double?>? qty,
    Value<String?>? unit,
    Value<DateTime?>? useBy,
    Value<int>? rowid,
  }) {
    return PantryStocksCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      ingredientId: ingredientId ?? this.ingredientId,
      name: name ?? this.name,
      location: location ?? this.location,
      qty: qty ?? this.qty,
      unit: unit ?? this.unit,
      useBy: useBy ?? this.useBy,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (ingredientId.present) {
      map['ingredient_id'] = Variable<String>(ingredientId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (qty.present) {
      map['qty'] = Variable<double>(qty.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (useBy.present) {
      map['use_by'] = Variable<DateTime>(useBy.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PantryStocksCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('ingredientId: $ingredientId, ')
          ..write('name: $name, ')
          ..write('location: $location, ')
          ..write('qty: $qty, ')
          ..write('unit: $unit, ')
          ..write('useBy: $useBy, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FreezerBagsTable extends FreezerBags
    with TableInfo<$FreezerBagsTable, FreezerBag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FreezerBagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dishIdMeta = const VerificationMeta('dishId');
  @override
  late final GeneratedColumn<String> dishId = GeneratedColumn<String>(
    'dish_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _proteinMeta = const VerificationMeta(
    'protein',
  );
  @override
  late final GeneratedColumn<String> protein = GeneratedColumn<String>(
    'protein',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _treatmentMeta = const VerificationMeta(
    'treatment',
  );
  @override
  late final GeneratedColumn<String> treatment = GeneratedColumn<String>(
    'treatment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _splitMeta = const VerificationMeta('split');
  @override
  late final GeneratedColumn<String> split = GeneratedColumn<String>(
    'split',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cookDayMeta = const VerificationMeta(
    'cookDay',
  );
  @override
  late final GeneratedColumn<DateTime> cookDay = GeneratedColumn<DateTime>(
    'cook_day',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _packedOnMeta = const VerificationMeta(
    'packedOn',
  );
  @override
  late final GeneratedColumn<DateTime> packedOn = GeneratedColumn<DateTime>(
    'packed_on',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _useByMeta = const VerificationMeta('useBy');
  @override
  late final GeneratedColumn<DateTime> useBy = GeneratedColumn<DateTime>(
    'use_by',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('freezer'),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('frozen'),
  );
  static const VerificationMeta _atThawMeta = const VerificationMeta('atThaw');
  @override
  late final GeneratedColumn<String> atThaw = GeneratedColumn<String>(
    'at_thaw',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _emergencyBufferMeta = const VerificationMeta(
    'emergencyBuffer',
  );
  @override
  late final GeneratedColumn<bool> emergencyBuffer = GeneratedColumn<bool>(
    'emergency_buffer',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("emergency_buffer" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    dishId,
    label,
    protein,
    treatment,
    split,
    cookDay,
    packedOn,
    useBy,
    location,
    status,
    atThaw,
    emergencyBuffer,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'freezer_bags';
  @override
  VerificationContext validateIntegrity(
    Insertable<FreezerBag> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('dish_id')) {
      context.handle(
        _dishIdMeta,
        dishId.isAcceptableOrUnknown(data['dish_id']!, _dishIdMeta),
      );
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('protein')) {
      context.handle(
        _proteinMeta,
        protein.isAcceptableOrUnknown(data['protein']!, _proteinMeta),
      );
    }
    if (data.containsKey('treatment')) {
      context.handle(
        _treatmentMeta,
        treatment.isAcceptableOrUnknown(data['treatment']!, _treatmentMeta),
      );
    }
    if (data.containsKey('split')) {
      context.handle(
        _splitMeta,
        split.isAcceptableOrUnknown(data['split']!, _splitMeta),
      );
    }
    if (data.containsKey('cook_day')) {
      context.handle(
        _cookDayMeta,
        cookDay.isAcceptableOrUnknown(data['cook_day']!, _cookDayMeta),
      );
    }
    if (data.containsKey('packed_on')) {
      context.handle(
        _packedOnMeta,
        packedOn.isAcceptableOrUnknown(data['packed_on']!, _packedOnMeta),
      );
    } else if (isInserting) {
      context.missing(_packedOnMeta);
    }
    if (data.containsKey('use_by')) {
      context.handle(
        _useByMeta,
        useBy.isAcceptableOrUnknown(data['use_by']!, _useByMeta),
      );
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('at_thaw')) {
      context.handle(
        _atThawMeta,
        atThaw.isAcceptableOrUnknown(data['at_thaw']!, _atThawMeta),
      );
    }
    if (data.containsKey('emergency_buffer')) {
      context.handle(
        _emergencyBufferMeta,
        emergencyBuffer.isAcceptableOrUnknown(
          data['emergency_buffer']!,
          _emergencyBufferMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FreezerBag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FreezerBag(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      dishId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dish_id'],
      ),
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      protein: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}protein'],
      ),
      treatment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}treatment'],
      ),
      split: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}split'],
      ),
      cookDay: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cook_day'],
      ),
      packedOn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}packed_on'],
      )!,
      useBy: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}use_by'],
      ),
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      atThaw: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}at_thaw'],
      ),
      emergencyBuffer: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}emergency_buffer'],
      )!,
    );
  }

  @override
  $FreezerBagsTable createAlias(String alias) {
    return $FreezerBagsTable(attachedDatabase, alias);
  }
}

class FreezerBag extends DataClass implements Insertable<FreezerBag> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String? dishId;
  final String label;
  final String? protein;
  final String? treatment;
  final String? split;

  /// The day it is planned to be cooked
  final DateTime? cookDay;
  final DateTime packedOn;
  final DateTime? useBy;

  /// freezer | fridge
  final String location;

  /// frozen | thawing | used | discarded
  final String status;

  /// Text added at thaw (acid etc.)
  final String? atThaw;
  final bool emergencyBuffer;
  const FreezerBag({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    this.dishId,
    required this.label,
    this.protein,
    this.treatment,
    this.split,
    this.cookDay,
    required this.packedOn,
    this.useBy,
    required this.location,
    required this.status,
    this.atThaw,
    required this.emergencyBuffer,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    if (!nullToAbsent || dishId != null) {
      map['dish_id'] = Variable<String>(dishId);
    }
    map['label'] = Variable<String>(label);
    if (!nullToAbsent || protein != null) {
      map['protein'] = Variable<String>(protein);
    }
    if (!nullToAbsent || treatment != null) {
      map['treatment'] = Variable<String>(treatment);
    }
    if (!nullToAbsent || split != null) {
      map['split'] = Variable<String>(split);
    }
    if (!nullToAbsent || cookDay != null) {
      map['cook_day'] = Variable<DateTime>(cookDay);
    }
    map['packed_on'] = Variable<DateTime>(packedOn);
    if (!nullToAbsent || useBy != null) {
      map['use_by'] = Variable<DateTime>(useBy);
    }
    map['location'] = Variable<String>(location);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || atThaw != null) {
      map['at_thaw'] = Variable<String>(atThaw);
    }
    map['emergency_buffer'] = Variable<bool>(emergencyBuffer);
    return map;
  }

  FreezerBagsCompanion toCompanion(bool nullToAbsent) {
    return FreezerBagsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      dishId: dishId == null && nullToAbsent
          ? const Value.absent()
          : Value(dishId),
      label: Value(label),
      protein: protein == null && nullToAbsent
          ? const Value.absent()
          : Value(protein),
      treatment: treatment == null && nullToAbsent
          ? const Value.absent()
          : Value(treatment),
      split: split == null && nullToAbsent
          ? const Value.absent()
          : Value(split),
      cookDay: cookDay == null && nullToAbsent
          ? const Value.absent()
          : Value(cookDay),
      packedOn: Value(packedOn),
      useBy: useBy == null && nullToAbsent
          ? const Value.absent()
          : Value(useBy),
      location: Value(location),
      status: Value(status),
      atThaw: atThaw == null && nullToAbsent
          ? const Value.absent()
          : Value(atThaw),
      emergencyBuffer: Value(emergencyBuffer),
    );
  }

  factory FreezerBag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FreezerBag(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      dishId: serializer.fromJson<String?>(json['dishId']),
      label: serializer.fromJson<String>(json['label']),
      protein: serializer.fromJson<String?>(json['protein']),
      treatment: serializer.fromJson<String?>(json['treatment']),
      split: serializer.fromJson<String?>(json['split']),
      cookDay: serializer.fromJson<DateTime?>(json['cookDay']),
      packedOn: serializer.fromJson<DateTime>(json['packedOn']),
      useBy: serializer.fromJson<DateTime?>(json['useBy']),
      location: serializer.fromJson<String>(json['location']),
      status: serializer.fromJson<String>(json['status']),
      atThaw: serializer.fromJson<String?>(json['atThaw']),
      emergencyBuffer: serializer.fromJson<bool>(json['emergencyBuffer']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'dishId': serializer.toJson<String?>(dishId),
      'label': serializer.toJson<String>(label),
      'protein': serializer.toJson<String?>(protein),
      'treatment': serializer.toJson<String?>(treatment),
      'split': serializer.toJson<String?>(split),
      'cookDay': serializer.toJson<DateTime?>(cookDay),
      'packedOn': serializer.toJson<DateTime>(packedOn),
      'useBy': serializer.toJson<DateTime?>(useBy),
      'location': serializer.toJson<String>(location),
      'status': serializer.toJson<String>(status),
      'atThaw': serializer.toJson<String?>(atThaw),
      'emergencyBuffer': serializer.toJson<bool>(emergencyBuffer),
    };
  }

  FreezerBag copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    Value<String?> dishId = const Value.absent(),
    String? label,
    Value<String?> protein = const Value.absent(),
    Value<String?> treatment = const Value.absent(),
    Value<String?> split = const Value.absent(),
    Value<DateTime?> cookDay = const Value.absent(),
    DateTime? packedOn,
    Value<DateTime?> useBy = const Value.absent(),
    String? location,
    String? status,
    Value<String?> atThaw = const Value.absent(),
    bool? emergencyBuffer,
  }) => FreezerBag(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    dishId: dishId.present ? dishId.value : this.dishId,
    label: label ?? this.label,
    protein: protein.present ? protein.value : this.protein,
    treatment: treatment.present ? treatment.value : this.treatment,
    split: split.present ? split.value : this.split,
    cookDay: cookDay.present ? cookDay.value : this.cookDay,
    packedOn: packedOn ?? this.packedOn,
    useBy: useBy.present ? useBy.value : this.useBy,
    location: location ?? this.location,
    status: status ?? this.status,
    atThaw: atThaw.present ? atThaw.value : this.atThaw,
    emergencyBuffer: emergencyBuffer ?? this.emergencyBuffer,
  );
  FreezerBag copyWithCompanion(FreezerBagsCompanion data) {
    return FreezerBag(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      dishId: data.dishId.present ? data.dishId.value : this.dishId,
      label: data.label.present ? data.label.value : this.label,
      protein: data.protein.present ? data.protein.value : this.protein,
      treatment: data.treatment.present ? data.treatment.value : this.treatment,
      split: data.split.present ? data.split.value : this.split,
      cookDay: data.cookDay.present ? data.cookDay.value : this.cookDay,
      packedOn: data.packedOn.present ? data.packedOn.value : this.packedOn,
      useBy: data.useBy.present ? data.useBy.value : this.useBy,
      location: data.location.present ? data.location.value : this.location,
      status: data.status.present ? data.status.value : this.status,
      atThaw: data.atThaw.present ? data.atThaw.value : this.atThaw,
      emergencyBuffer: data.emergencyBuffer.present
          ? data.emergencyBuffer.value
          : this.emergencyBuffer,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FreezerBag(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('dishId: $dishId, ')
          ..write('label: $label, ')
          ..write('protein: $protein, ')
          ..write('treatment: $treatment, ')
          ..write('split: $split, ')
          ..write('cookDay: $cookDay, ')
          ..write('packedOn: $packedOn, ')
          ..write('useBy: $useBy, ')
          ..write('location: $location, ')
          ..write('status: $status, ')
          ..write('atThaw: $atThaw, ')
          ..write('emergencyBuffer: $emergencyBuffer')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    dishId,
    label,
    protein,
    treatment,
    split,
    cookDay,
    packedOn,
    useBy,
    location,
    status,
    atThaw,
    emergencyBuffer,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FreezerBag &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.dishId == this.dishId &&
          other.label == this.label &&
          other.protein == this.protein &&
          other.treatment == this.treatment &&
          other.split == this.split &&
          other.cookDay == this.cookDay &&
          other.packedOn == this.packedOn &&
          other.useBy == this.useBy &&
          other.location == this.location &&
          other.status == this.status &&
          other.atThaw == this.atThaw &&
          other.emergencyBuffer == this.emergencyBuffer);
}

class FreezerBagsCompanion extends UpdateCompanion<FreezerBag> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String?> dishId;
  final Value<String> label;
  final Value<String?> protein;
  final Value<String?> treatment;
  final Value<String?> split;
  final Value<DateTime?> cookDay;
  final Value<DateTime> packedOn;
  final Value<DateTime?> useBy;
  final Value<String> location;
  final Value<String> status;
  final Value<String?> atThaw;
  final Value<bool> emergencyBuffer;
  final Value<int> rowid;
  const FreezerBagsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.dishId = const Value.absent(),
    this.label = const Value.absent(),
    this.protein = const Value.absent(),
    this.treatment = const Value.absent(),
    this.split = const Value.absent(),
    this.cookDay = const Value.absent(),
    this.packedOn = const Value.absent(),
    this.useBy = const Value.absent(),
    this.location = const Value.absent(),
    this.status = const Value.absent(),
    this.atThaw = const Value.absent(),
    this.emergencyBuffer = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FreezerBagsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.dishId = const Value.absent(),
    required String label,
    this.protein = const Value.absent(),
    this.treatment = const Value.absent(),
    this.split = const Value.absent(),
    this.cookDay = const Value.absent(),
    required DateTime packedOn,
    this.useBy = const Value.absent(),
    this.location = const Value.absent(),
    this.status = const Value.absent(),
    this.atThaw = const Value.absent(),
    this.emergencyBuffer = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       label = Value(label),
       packedOn = Value(packedOn);
  static Insertable<FreezerBag> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? dishId,
    Expression<String>? label,
    Expression<String>? protein,
    Expression<String>? treatment,
    Expression<String>? split,
    Expression<DateTime>? cookDay,
    Expression<DateTime>? packedOn,
    Expression<DateTime>? useBy,
    Expression<String>? location,
    Expression<String>? status,
    Expression<String>? atThaw,
    Expression<bool>? emergencyBuffer,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (dishId != null) 'dish_id': dishId,
      if (label != null) 'label': label,
      if (protein != null) 'protein': protein,
      if (treatment != null) 'treatment': treatment,
      if (split != null) 'split': split,
      if (cookDay != null) 'cook_day': cookDay,
      if (packedOn != null) 'packed_on': packedOn,
      if (useBy != null) 'use_by': useBy,
      if (location != null) 'location': location,
      if (status != null) 'status': status,
      if (atThaw != null) 'at_thaw': atThaw,
      if (emergencyBuffer != null) 'emergency_buffer': emergencyBuffer,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FreezerBagsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String?>? dishId,
    Value<String>? label,
    Value<String?>? protein,
    Value<String?>? treatment,
    Value<String?>? split,
    Value<DateTime?>? cookDay,
    Value<DateTime>? packedOn,
    Value<DateTime?>? useBy,
    Value<String>? location,
    Value<String>? status,
    Value<String?>? atThaw,
    Value<bool>? emergencyBuffer,
    Value<int>? rowid,
  }) {
    return FreezerBagsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      dishId: dishId ?? this.dishId,
      label: label ?? this.label,
      protein: protein ?? this.protein,
      treatment: treatment ?? this.treatment,
      split: split ?? this.split,
      cookDay: cookDay ?? this.cookDay,
      packedOn: packedOn ?? this.packedOn,
      useBy: useBy ?? this.useBy,
      location: location ?? this.location,
      status: status ?? this.status,
      atThaw: atThaw ?? this.atThaw,
      emergencyBuffer: emergencyBuffer ?? this.emergencyBuffer,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (dishId.present) {
      map['dish_id'] = Variable<String>(dishId.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (protein.present) {
      map['protein'] = Variable<String>(protein.value);
    }
    if (treatment.present) {
      map['treatment'] = Variable<String>(treatment.value);
    }
    if (split.present) {
      map['split'] = Variable<String>(split.value);
    }
    if (cookDay.present) {
      map['cook_day'] = Variable<DateTime>(cookDay.value);
    }
    if (packedOn.present) {
      map['packed_on'] = Variable<DateTime>(packedOn.value);
    }
    if (useBy.present) {
      map['use_by'] = Variable<DateTime>(useBy.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (atThaw.present) {
      map['at_thaw'] = Variable<String>(atThaw.value);
    }
    if (emergencyBuffer.present) {
      map['emergency_buffer'] = Variable<bool>(emergencyBuffer.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FreezerBagsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('dishId: $dishId, ')
          ..write('label: $label, ')
          ..write('protein: $protein, ')
          ..write('treatment: $treatment, ')
          ..write('split: $split, ')
          ..write('cookDay: $cookDay, ')
          ..write('packedOn: $packedOn, ')
          ..write('useBy: $useBy, ')
          ..write('location: $location, ')
          ..write('status: $status, ')
          ..write('atThaw: $atThaw, ')
          ..write('emergencyBuffer: $emergencyBuffer, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PrepSessionsTable extends PrepSessions
    with TableInfo<$PrepSessionsTable, PrepSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PrepSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timelineJsonMeta = const VerificationMeta(
    'timelineJson',
  );
  @override
  late final GeneratedColumn<String> timelineJson = GeneratedColumn<String>(
    'timeline_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _doneJsonMeta = const VerificationMeta(
    'doneJson',
  );
  @override
  late final GeneratedColumn<String> doneJson = GeneratedColumn<String>(
    'done_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _startAtMeta = const VerificationMeta(
    'startAt',
  );
  @override
  late final GeneratedColumn<DateTime> startAt = GeneratedColumn<DateTime>(
    'start_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    day,
    kind,
    timelineJson,
    doneJson,
    startAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'prep_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<PrepSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('timeline_json')) {
      context.handle(
        _timelineJsonMeta,
        timelineJson.isAcceptableOrUnknown(
          data['timeline_json']!,
          _timelineJsonMeta,
        ),
      );
    }
    if (data.containsKey('done_json')) {
      context.handle(
        _doneJsonMeta,
        doneJson.isAcceptableOrUnknown(data['done_json']!, _doneJsonMeta),
      );
    }
    if (data.containsKey('start_at')) {
      context.handle(
        _startAtMeta,
        startAt.isAcceptableOrUnknown(data['start_at']!, _startAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PrepSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PrepSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      timelineJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timeline_json'],
      )!,
      doneJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}done_json'],
      )!,
      startAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}start_at'],
      ),
    );
  }

  @override
  $PrepSessionsTable createAlias(String alias) {
    return $PrepSessionsTable(attachedDatabase, alias);
  }
}

class PrepSession extends DataClass implements Insertable<PrepSession> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final DateTime day;

  /// friday | saturday | midweek
  final String kind;

  /// JSON List<ScheduledTask>
  final String timelineJson;

  /// JSON Map<taskId, bool> done flags
  final String doneJson;
  final DateTime? startAt;
  const PrepSession({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.day,
    required this.kind,
    required this.timelineJson,
    required this.doneJson,
    this.startAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['day'] = Variable<DateTime>(day);
    map['kind'] = Variable<String>(kind);
    map['timeline_json'] = Variable<String>(timelineJson);
    map['done_json'] = Variable<String>(doneJson);
    if (!nullToAbsent || startAt != null) {
      map['start_at'] = Variable<DateTime>(startAt);
    }
    return map;
  }

  PrepSessionsCompanion toCompanion(bool nullToAbsent) {
    return PrepSessionsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      day: Value(day),
      kind: Value(kind),
      timelineJson: Value(timelineJson),
      doneJson: Value(doneJson),
      startAt: startAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startAt),
    );
  }

  factory PrepSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PrepSession(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      day: serializer.fromJson<DateTime>(json['day']),
      kind: serializer.fromJson<String>(json['kind']),
      timelineJson: serializer.fromJson<String>(json['timelineJson']),
      doneJson: serializer.fromJson<String>(json['doneJson']),
      startAt: serializer.fromJson<DateTime?>(json['startAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'day': serializer.toJson<DateTime>(day),
      'kind': serializer.toJson<String>(kind),
      'timelineJson': serializer.toJson<String>(timelineJson),
      'doneJson': serializer.toJson<String>(doneJson),
      'startAt': serializer.toJson<DateTime?>(startAt),
    };
  }

  PrepSession copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    DateTime? day,
    String? kind,
    String? timelineJson,
    String? doneJson,
    Value<DateTime?> startAt = const Value.absent(),
  }) => PrepSession(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    day: day ?? this.day,
    kind: kind ?? this.kind,
    timelineJson: timelineJson ?? this.timelineJson,
    doneJson: doneJson ?? this.doneJson,
    startAt: startAt.present ? startAt.value : this.startAt,
  );
  PrepSession copyWithCompanion(PrepSessionsCompanion data) {
    return PrepSession(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      day: data.day.present ? data.day.value : this.day,
      kind: data.kind.present ? data.kind.value : this.kind,
      timelineJson: data.timelineJson.present
          ? data.timelineJson.value
          : this.timelineJson,
      doneJson: data.doneJson.present ? data.doneJson.value : this.doneJson,
      startAt: data.startAt.present ? data.startAt.value : this.startAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PrepSession(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('timelineJson: $timelineJson, ')
          ..write('doneJson: $doneJson, ')
          ..write('startAt: $startAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    day,
    kind,
    timelineJson,
    doneJson,
    startAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PrepSession &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.day == this.day &&
          other.kind == this.kind &&
          other.timelineJson == this.timelineJson &&
          other.doneJson == this.doneJson &&
          other.startAt == this.startAt);
}

class PrepSessionsCompanion extends UpdateCompanion<PrepSession> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<DateTime> day;
  final Value<String> kind;
  final Value<String> timelineJson;
  final Value<String> doneJson;
  final Value<DateTime?> startAt;
  final Value<int> rowid;
  const PrepSessionsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.day = const Value.absent(),
    this.kind = const Value.absent(),
    this.timelineJson = const Value.absent(),
    this.doneJson = const Value.absent(),
    this.startAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PrepSessionsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required DateTime day,
    required String kind,
    this.timelineJson = const Value.absent(),
    this.doneJson = const Value.absent(),
    this.startAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       day = Value(day),
       kind = Value(kind);
  static Insertable<PrepSession> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<DateTime>? day,
    Expression<String>? kind,
    Expression<String>? timelineJson,
    Expression<String>? doneJson,
    Expression<DateTime>? startAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (day != null) 'day': day,
      if (kind != null) 'kind': kind,
      if (timelineJson != null) 'timeline_json': timelineJson,
      if (doneJson != null) 'done_json': doneJson,
      if (startAt != null) 'start_at': startAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PrepSessionsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<DateTime>? day,
    Value<String>? kind,
    Value<String>? timelineJson,
    Value<String>? doneJson,
    Value<DateTime?>? startAt,
    Value<int>? rowid,
  }) {
    return PrepSessionsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      day: day ?? this.day,
      kind: kind ?? this.kind,
      timelineJson: timelineJson ?? this.timelineJson,
      doneJson: doneJson ?? this.doneJson,
      startAt: startAt ?? this.startAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (timelineJson.present) {
      map['timeline_json'] = Variable<String>(timelineJson.value);
    }
    if (doneJson.present) {
      map['done_json'] = Variable<String>(doneJson.value);
    }
    if (startAt.present) {
      map['start_at'] = Variable<DateTime>(startAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PrepSessionsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('day: $day, ')
          ..write('kind: $kind, ')
          ..write('timelineJson: $timelineJson, ')
          ..write('doneJson: $doneJson, ')
          ..write('startAt: $startAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PrepBatchesTable extends PrepBatches
    with TableInfo<$PrepBatchesTable, PrepBatch> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PrepBatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _componentIdMeta = const VerificationMeta(
    'componentId',
  );
  @override
  late final GeneratedColumn<String> componentId = GeneratedColumn<String>(
    'component_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _madeOnMeta = const VerificationMeta('madeOn');
  @override
  late final GeneratedColumn<DateTime> madeOn = GeneratedColumn<DateTime>(
    'made_on',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _useByMeta = const VerificationMeta('useBy');
  @override
  late final GeneratedColumn<DateTime> useBy = GeneratedColumn<DateTime>(
    'use_by',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qtyMeta = const VerificationMeta('qty');
  @override
  late final GeneratedColumn<double> qty = GeneratedColumn<double>(
    'qty',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qtyLeftMeta = const VerificationMeta(
    'qtyLeft',
  );
  @override
  late final GeneratedColumn<double> qtyLeft = GeneratedColumn<double>(
    'qty_left',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('g'),
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('fridge'),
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    componentId,
    name,
    madeOn,
    useBy,
    qty,
    qtyLeft,
    unit,
    location,
    sessionId,
    status,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'prep_batches';
  @override
  VerificationContext validateIntegrity(
    Insertable<PrepBatch> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('component_id')) {
      context.handle(
        _componentIdMeta,
        componentId.isAcceptableOrUnknown(
          data['component_id']!,
          _componentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_componentIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('made_on')) {
      context.handle(
        _madeOnMeta,
        madeOn.isAcceptableOrUnknown(data['made_on']!, _madeOnMeta),
      );
    } else if (isInserting) {
      context.missing(_madeOnMeta);
    }
    if (data.containsKey('use_by')) {
      context.handle(
        _useByMeta,
        useBy.isAcceptableOrUnknown(data['use_by']!, _useByMeta),
      );
    } else if (isInserting) {
      context.missing(_useByMeta);
    }
    if (data.containsKey('qty')) {
      context.handle(
        _qtyMeta,
        qty.isAcceptableOrUnknown(data['qty']!, _qtyMeta),
      );
    } else if (isInserting) {
      context.missing(_qtyMeta);
    }
    if (data.containsKey('qty_left')) {
      context.handle(
        _qtyLeftMeta,
        qtyLeft.isAcceptableOrUnknown(data['qty_left']!, _qtyLeftMeta),
      );
    } else if (isInserting) {
      context.missing(_qtyLeftMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PrepBatch map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PrepBatch(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      componentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}component_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      madeOn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}made_on'],
      )!,
      useBy: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}use_by'],
      )!,
      qty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qty'],
      )!,
      qtyLeft: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qty_left'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
    );
  }

  @override
  $PrepBatchesTable createAlias(String alias) {
    return $PrepBatchesTable(attachedDatabase, alias);
  }
}

class PrepBatch extends DataClass implements Insertable<PrepBatch> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String componentId;
  final String name;
  final DateTime madeOn;
  final DateTime useBy;
  final double qty;
  final double qtyLeft;

  /// g | ml | pc
  final String unit;

  /// fridge | freezer
  final String location;
  final String? sessionId;

  /// active | used | discarded
  final String status;
  const PrepBatch({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.componentId,
    required this.name,
    required this.madeOn,
    required this.useBy,
    required this.qty,
    required this.qtyLeft,
    required this.unit,
    required this.location,
    this.sessionId,
    required this.status,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['component_id'] = Variable<String>(componentId);
    map['name'] = Variable<String>(name);
    map['made_on'] = Variable<DateTime>(madeOn);
    map['use_by'] = Variable<DateTime>(useBy);
    map['qty'] = Variable<double>(qty);
    map['qty_left'] = Variable<double>(qtyLeft);
    map['unit'] = Variable<String>(unit);
    map['location'] = Variable<String>(location);
    if (!nullToAbsent || sessionId != null) {
      map['session_id'] = Variable<String>(sessionId);
    }
    map['status'] = Variable<String>(status);
    return map;
  }

  PrepBatchesCompanion toCompanion(bool nullToAbsent) {
    return PrepBatchesCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      componentId: Value(componentId),
      name: Value(name),
      madeOn: Value(madeOn),
      useBy: Value(useBy),
      qty: Value(qty),
      qtyLeft: Value(qtyLeft),
      unit: Value(unit),
      location: Value(location),
      sessionId: sessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionId),
      status: Value(status),
    );
  }

  factory PrepBatch.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PrepBatch(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      componentId: serializer.fromJson<String>(json['componentId']),
      name: serializer.fromJson<String>(json['name']),
      madeOn: serializer.fromJson<DateTime>(json['madeOn']),
      useBy: serializer.fromJson<DateTime>(json['useBy']),
      qty: serializer.fromJson<double>(json['qty']),
      qtyLeft: serializer.fromJson<double>(json['qtyLeft']),
      unit: serializer.fromJson<String>(json['unit']),
      location: serializer.fromJson<String>(json['location']),
      sessionId: serializer.fromJson<String?>(json['sessionId']),
      status: serializer.fromJson<String>(json['status']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'componentId': serializer.toJson<String>(componentId),
      'name': serializer.toJson<String>(name),
      'madeOn': serializer.toJson<DateTime>(madeOn),
      'useBy': serializer.toJson<DateTime>(useBy),
      'qty': serializer.toJson<double>(qty),
      'qtyLeft': serializer.toJson<double>(qtyLeft),
      'unit': serializer.toJson<String>(unit),
      'location': serializer.toJson<String>(location),
      'sessionId': serializer.toJson<String?>(sessionId),
      'status': serializer.toJson<String>(status),
    };
  }

  PrepBatch copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? componentId,
    String? name,
    DateTime? madeOn,
    DateTime? useBy,
    double? qty,
    double? qtyLeft,
    String? unit,
    String? location,
    Value<String?> sessionId = const Value.absent(),
    String? status,
  }) => PrepBatch(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    componentId: componentId ?? this.componentId,
    name: name ?? this.name,
    madeOn: madeOn ?? this.madeOn,
    useBy: useBy ?? this.useBy,
    qty: qty ?? this.qty,
    qtyLeft: qtyLeft ?? this.qtyLeft,
    unit: unit ?? this.unit,
    location: location ?? this.location,
    sessionId: sessionId.present ? sessionId.value : this.sessionId,
    status: status ?? this.status,
  );
  PrepBatch copyWithCompanion(PrepBatchesCompanion data) {
    return PrepBatch(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      componentId: data.componentId.present
          ? data.componentId.value
          : this.componentId,
      name: data.name.present ? data.name.value : this.name,
      madeOn: data.madeOn.present ? data.madeOn.value : this.madeOn,
      useBy: data.useBy.present ? data.useBy.value : this.useBy,
      qty: data.qty.present ? data.qty.value : this.qty,
      qtyLeft: data.qtyLeft.present ? data.qtyLeft.value : this.qtyLeft,
      unit: data.unit.present ? data.unit.value : this.unit,
      location: data.location.present ? data.location.value : this.location,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      status: data.status.present ? data.status.value : this.status,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PrepBatch(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('componentId: $componentId, ')
          ..write('name: $name, ')
          ..write('madeOn: $madeOn, ')
          ..write('useBy: $useBy, ')
          ..write('qty: $qty, ')
          ..write('qtyLeft: $qtyLeft, ')
          ..write('unit: $unit, ')
          ..write('location: $location, ')
          ..write('sessionId: $sessionId, ')
          ..write('status: $status')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    componentId,
    name,
    madeOn,
    useBy,
    qty,
    qtyLeft,
    unit,
    location,
    sessionId,
    status,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PrepBatch &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.componentId == this.componentId &&
          other.name == this.name &&
          other.madeOn == this.madeOn &&
          other.useBy == this.useBy &&
          other.qty == this.qty &&
          other.qtyLeft == this.qtyLeft &&
          other.unit == this.unit &&
          other.location == this.location &&
          other.sessionId == this.sessionId &&
          other.status == this.status);
}

class PrepBatchesCompanion extends UpdateCompanion<PrepBatch> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> componentId;
  final Value<String> name;
  final Value<DateTime> madeOn;
  final Value<DateTime> useBy;
  final Value<double> qty;
  final Value<double> qtyLeft;
  final Value<String> unit;
  final Value<String> location;
  final Value<String?> sessionId;
  final Value<String> status;
  final Value<int> rowid;
  const PrepBatchesCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.componentId = const Value.absent(),
    this.name = const Value.absent(),
    this.madeOn = const Value.absent(),
    this.useBy = const Value.absent(),
    this.qty = const Value.absent(),
    this.qtyLeft = const Value.absent(),
    this.unit = const Value.absent(),
    this.location = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.status = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PrepBatchesCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String componentId,
    required String name,
    required DateTime madeOn,
    required DateTime useBy,
    required double qty,
    required double qtyLeft,
    this.unit = const Value.absent(),
    this.location = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.status = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       componentId = Value(componentId),
       name = Value(name),
       madeOn = Value(madeOn),
       useBy = Value(useBy),
       qty = Value(qty),
       qtyLeft = Value(qtyLeft);
  static Insertable<PrepBatch> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? componentId,
    Expression<String>? name,
    Expression<DateTime>? madeOn,
    Expression<DateTime>? useBy,
    Expression<double>? qty,
    Expression<double>? qtyLeft,
    Expression<String>? unit,
    Expression<String>? location,
    Expression<String>? sessionId,
    Expression<String>? status,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (componentId != null) 'component_id': componentId,
      if (name != null) 'name': name,
      if (madeOn != null) 'made_on': madeOn,
      if (useBy != null) 'use_by': useBy,
      if (qty != null) 'qty': qty,
      if (qtyLeft != null) 'qty_left': qtyLeft,
      if (unit != null) 'unit': unit,
      if (location != null) 'location': location,
      if (sessionId != null) 'session_id': sessionId,
      if (status != null) 'status': status,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PrepBatchesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? componentId,
    Value<String>? name,
    Value<DateTime>? madeOn,
    Value<DateTime>? useBy,
    Value<double>? qty,
    Value<double>? qtyLeft,
    Value<String>? unit,
    Value<String>? location,
    Value<String?>? sessionId,
    Value<String>? status,
    Value<int>? rowid,
  }) {
    return PrepBatchesCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      componentId: componentId ?? this.componentId,
      name: name ?? this.name,
      madeOn: madeOn ?? this.madeOn,
      useBy: useBy ?? this.useBy,
      qty: qty ?? this.qty,
      qtyLeft: qtyLeft ?? this.qtyLeft,
      unit: unit ?? this.unit,
      location: location ?? this.location,
      sessionId: sessionId ?? this.sessionId,
      status: status ?? this.status,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (componentId.present) {
      map['component_id'] = Variable<String>(componentId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (madeOn.present) {
      map['made_on'] = Variable<DateTime>(madeOn.value);
    }
    if (useBy.present) {
      map['use_by'] = Variable<DateTime>(useBy.value);
    }
    if (qty.present) {
      map['qty'] = Variable<double>(qty.value);
    }
    if (qtyLeft.present) {
      map['qty_left'] = Variable<double>(qtyLeft.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PrepBatchesCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('componentId: $componentId, ')
          ..write('name: $name, ')
          ..write('madeOn: $madeOn, ')
          ..write('useBy: $useBy, ')
          ..write('qty: $qty, ')
          ..write('qtyLeft: $qtyLeft, ')
          ..write('unit: $unit, ')
          ..write('location: $location, ')
          ..write('sessionId: $sessionId, ')
          ..write('status: $status, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RatingsTable extends Ratings with TableInfo<$RatingsTable, Rating> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RatingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dishIdMeta = const VerificationMeta('dishId');
  @override
  late final GeneratedColumn<String> dishId = GeneratedColumn<String>(
    'dish_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _personMeta = const VerificationMeta('person');
  @override
  late final GeneratedColumn<String> person = GeneratedColumn<String>(
    'person',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verdictMeta = const VerificationMeta(
    'verdict',
  );
  @override
  late final GeneratedColumn<String> verdict = GeneratedColumn<String>(
    'verdict',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _starsMeta = const VerificationMeta('stars');
  @override
  late final GeneratedColumn<int> stars = GeneratedColumn<int>(
    'stars',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    dishId,
    person,
    day,
    verdict,
    stars,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ratings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Rating> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('dish_id')) {
      context.handle(
        _dishIdMeta,
        dishId.isAcceptableOrUnknown(data['dish_id']!, _dishIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dishIdMeta);
    }
    if (data.containsKey('person')) {
      context.handle(
        _personMeta,
        person.isAcceptableOrUnknown(data['person']!, _personMeta),
      );
    } else if (isInserting) {
      context.missing(_personMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('verdict')) {
      context.handle(
        _verdictMeta,
        verdict.isAcceptableOrUnknown(data['verdict']!, _verdictMeta),
      );
    } else if (isInserting) {
      context.missing(_verdictMeta);
    }
    if (data.containsKey('stars')) {
      context.handle(
        _starsMeta,
        stars.isAcceptableOrUnknown(data['stars']!, _starsMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Rating map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Rating(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      dishId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dish_id'],
      )!,
      person: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      verdict: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}verdict'],
      )!,
      stars: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stars'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $RatingsTable createAlias(String alias) {
    return $RatingsTable(attachedDatabase, alias);
  }
}

class Rating extends DataClass implements Insertable<Rating> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String dishId;
  final String person;
  final DateTime day;

  /// keep | tweak | drop
  final String verdict;
  final int? stars;
  final String? note;
  const Rating({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.dishId,
    required this.person,
    required this.day,
    required this.verdict,
    this.stars,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['dish_id'] = Variable<String>(dishId);
    map['person'] = Variable<String>(person);
    map['day'] = Variable<DateTime>(day);
    map['verdict'] = Variable<String>(verdict);
    if (!nullToAbsent || stars != null) {
      map['stars'] = Variable<int>(stars);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  RatingsCompanion toCompanion(bool nullToAbsent) {
    return RatingsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      dishId: Value(dishId),
      person: Value(person),
      day: Value(day),
      verdict: Value(verdict),
      stars: stars == null && nullToAbsent
          ? const Value.absent()
          : Value(stars),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory Rating.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Rating(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      dishId: serializer.fromJson<String>(json['dishId']),
      person: serializer.fromJson<String>(json['person']),
      day: serializer.fromJson<DateTime>(json['day']),
      verdict: serializer.fromJson<String>(json['verdict']),
      stars: serializer.fromJson<int?>(json['stars']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'dishId': serializer.toJson<String>(dishId),
      'person': serializer.toJson<String>(person),
      'day': serializer.toJson<DateTime>(day),
      'verdict': serializer.toJson<String>(verdict),
      'stars': serializer.toJson<int?>(stars),
      'note': serializer.toJson<String?>(note),
    };
  }

  Rating copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? dishId,
    String? person,
    DateTime? day,
    String? verdict,
    Value<int?> stars = const Value.absent(),
    Value<String?> note = const Value.absent(),
  }) => Rating(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    dishId: dishId ?? this.dishId,
    person: person ?? this.person,
    day: day ?? this.day,
    verdict: verdict ?? this.verdict,
    stars: stars.present ? stars.value : this.stars,
    note: note.present ? note.value : this.note,
  );
  Rating copyWithCompanion(RatingsCompanion data) {
    return Rating(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      dishId: data.dishId.present ? data.dishId.value : this.dishId,
      person: data.person.present ? data.person.value : this.person,
      day: data.day.present ? data.day.value : this.day,
      verdict: data.verdict.present ? data.verdict.value : this.verdict,
      stars: data.stars.present ? data.stars.value : this.stars,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Rating(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('dishId: $dishId, ')
          ..write('person: $person, ')
          ..write('day: $day, ')
          ..write('verdict: $verdict, ')
          ..write('stars: $stars, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    dishId,
    person,
    day,
    verdict,
    stars,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Rating &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.dishId == this.dishId &&
          other.person == this.person &&
          other.day == this.day &&
          other.verdict == this.verdict &&
          other.stars == this.stars &&
          other.note == this.note);
}

class RatingsCompanion extends UpdateCompanion<Rating> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> dishId;
  final Value<String> person;
  final Value<DateTime> day;
  final Value<String> verdict;
  final Value<int?> stars;
  final Value<String?> note;
  final Value<int> rowid;
  const RatingsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.dishId = const Value.absent(),
    this.person = const Value.absent(),
    this.day = const Value.absent(),
    this.verdict = const Value.absent(),
    this.stars = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RatingsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String dishId,
    required String person,
    required DateTime day,
    required String verdict,
    this.stars = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dishId = Value(dishId),
       person = Value(person),
       day = Value(day),
       verdict = Value(verdict);
  static Insertable<Rating> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? dishId,
    Expression<String>? person,
    Expression<DateTime>? day,
    Expression<String>? verdict,
    Expression<int>? stars,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (dishId != null) 'dish_id': dishId,
      if (person != null) 'person': person,
      if (day != null) 'day': day,
      if (verdict != null) 'verdict': verdict,
      if (stars != null) 'stars': stars,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RatingsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? dishId,
    Value<String>? person,
    Value<DateTime>? day,
    Value<String>? verdict,
    Value<int?>? stars,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return RatingsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      dishId: dishId ?? this.dishId,
      person: person ?? this.person,
      day: day ?? this.day,
      verdict: verdict ?? this.verdict,
      stars: stars ?? this.stars,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (dishId.present) {
      map['dish_id'] = Variable<String>(dishId.value);
    }
    if (person.present) {
      map['person'] = Variable<String>(person.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (verdict.present) {
      map['verdict'] = Variable<String>(verdict.value);
    }
    if (stars.present) {
      map['stars'] = Variable<int>(stars.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RatingsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('dishId: $dishId, ')
          ..write('person: $person, ')
          ..write('day: $day, ')
          ..write('verdict: $verdict, ')
          ..write('stars: $stars, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WeighInsTable extends WeighIns with TableInfo<$WeighInsTable, WeighIn> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WeighInsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _personMeta = const VerificationMeta('person');
  @override
  late final GeneratedColumn<String> person = GeneratedColumn<String>(
    'person',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kgMeta = const VerificationMeta('kg');
  @override
  late final GeneratedColumn<double> kg = GeneratedColumn<double>(
    'kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _waistCmMeta = const VerificationMeta(
    'waistCm',
  );
  @override
  late final GeneratedColumn<double> waistCm = GeneratedColumn<double>(
    'waist_cm',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('manual'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    person,
    day,
    kg,
    waistCm,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'weigh_ins';
  @override
  VerificationContext validateIntegrity(
    Insertable<WeighIn> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('person')) {
      context.handle(
        _personMeta,
        person.isAcceptableOrUnknown(data['person']!, _personMeta),
      );
    } else if (isInserting) {
      context.missing(_personMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('kg')) {
      context.handle(_kgMeta, kg.isAcceptableOrUnknown(data['kg']!, _kgMeta));
    } else if (isInserting) {
      context.missing(_kgMeta);
    }
    if (data.containsKey('waist_cm')) {
      context.handle(
        _waistCmMeta,
        waistCm.isAcceptableOrUnknown(data['waist_cm']!, _waistCmMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WeighIn map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WeighIn(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      person: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      kg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}kg'],
      )!,
      waistCm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}waist_cm'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $WeighInsTable createAlias(String alias) {
    return $WeighInsTable(attachedDatabase, alias);
  }
}

class WeighIn extends DataClass implements Insertable<WeighIn> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String person;
  final DateTime day;
  final double kg;
  final double? waistCm;

  /// manual | health_connect
  final String source;
  const WeighIn({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.person,
    required this.day,
    required this.kg,
    this.waistCm,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['person'] = Variable<String>(person);
    map['day'] = Variable<DateTime>(day);
    map['kg'] = Variable<double>(kg);
    if (!nullToAbsent || waistCm != null) {
      map['waist_cm'] = Variable<double>(waistCm);
    }
    map['source'] = Variable<String>(source);
    return map;
  }

  WeighInsCompanion toCompanion(bool nullToAbsent) {
    return WeighInsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      person: Value(person),
      day: Value(day),
      kg: Value(kg),
      waistCm: waistCm == null && nullToAbsent
          ? const Value.absent()
          : Value(waistCm),
      source: Value(source),
    );
  }

  factory WeighIn.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WeighIn(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      person: serializer.fromJson<String>(json['person']),
      day: serializer.fromJson<DateTime>(json['day']),
      kg: serializer.fromJson<double>(json['kg']),
      waistCm: serializer.fromJson<double?>(json['waistCm']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'person': serializer.toJson<String>(person),
      'day': serializer.toJson<DateTime>(day),
      'kg': serializer.toJson<double>(kg),
      'waistCm': serializer.toJson<double?>(waistCm),
      'source': serializer.toJson<String>(source),
    };
  }

  WeighIn copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? person,
    DateTime? day,
    double? kg,
    Value<double?> waistCm = const Value.absent(),
    String? source,
  }) => WeighIn(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    person: person ?? this.person,
    day: day ?? this.day,
    kg: kg ?? this.kg,
    waistCm: waistCm.present ? waistCm.value : this.waistCm,
    source: source ?? this.source,
  );
  WeighIn copyWithCompanion(WeighInsCompanion data) {
    return WeighIn(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      person: data.person.present ? data.person.value : this.person,
      day: data.day.present ? data.day.value : this.day,
      kg: data.kg.present ? data.kg.value : this.kg,
      waistCm: data.waistCm.present ? data.waistCm.value : this.waistCm,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WeighIn(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('person: $person, ')
          ..write('day: $day, ')
          ..write('kg: $kg, ')
          ..write('waistCm: $waistCm, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, updatedAt, deleted, person, day, kg, waistCm, source);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WeighIn &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.person == this.person &&
          other.day == this.day &&
          other.kg == this.kg &&
          other.waistCm == this.waistCm &&
          other.source == this.source);
}

class WeighInsCompanion extends UpdateCompanion<WeighIn> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> person;
  final Value<DateTime> day;
  final Value<double> kg;
  final Value<double?> waistCm;
  final Value<String> source;
  final Value<int> rowid;
  const WeighInsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.person = const Value.absent(),
    this.day = const Value.absent(),
    this.kg = const Value.absent(),
    this.waistCm = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WeighInsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String person,
    required DateTime day,
    required double kg,
    this.waistCm = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       person = Value(person),
       day = Value(day),
       kg = Value(kg);
  static Insertable<WeighIn> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? person,
    Expression<DateTime>? day,
    Expression<double>? kg,
    Expression<double>? waistCm,
    Expression<String>? source,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (person != null) 'person': person,
      if (day != null) 'day': day,
      if (kg != null) 'kg': kg,
      if (waistCm != null) 'waist_cm': waistCm,
      if (source != null) 'source': source,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WeighInsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? person,
    Value<DateTime>? day,
    Value<double>? kg,
    Value<double?>? waistCm,
    Value<String>? source,
    Value<int>? rowid,
  }) {
    return WeighInsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      person: person ?? this.person,
      day: day ?? this.day,
      kg: kg ?? this.kg,
      waistCm: waistCm ?? this.waistCm,
      source: source ?? this.source,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (person.present) {
      map['person'] = Variable<String>(person.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (kg.present) {
      map['kg'] = Variable<double>(kg.value);
    }
    if (waistCm.present) {
      map['waist_cm'] = Variable<double>(waistCm.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WeighInsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('person: $person, ')
          ..write('day: $day, ')
          ..write('kg: $kg, ')
          ..write('waistCm: $waistCm, ')
          ..write('source: $source, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DailyMetricsTable extends DailyMetrics
    with TableInfo<$DailyMetricsTable, DailyMetric> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyMetricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _personMeta = const VerificationMeta('person');
  @override
  late final GeneratedColumn<String> person = GeneratedColumn<String>(
    'person',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stepsMeta = const VerificationMeta('steps');
  @override
  late final GeneratedColumn<int> steps = GeneratedColumn<int>(
    'steps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sleepHoursMeta = const VerificationMeta(
    'sleepHours',
  );
  @override
  late final GeneratedColumn<double> sleepHours = GeneratedColumn<double>(
    'sleep_hours',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _systolicMeta = const VerificationMeta(
    'systolic',
  );
  @override
  late final GeneratedColumn<int> systolic = GeneratedColumn<int>(
    'systolic',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _diastolicMeta = const VerificationMeta(
    'diastolic',
  );
  @override
  late final GeneratedColumn<int> diastolic = GeneratedColumn<int>(
    'diastolic',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fastingGlucoseMeta = const VerificationMeta(
    'fastingGlucose',
  );
  @override
  late final GeneratedColumn<double> fastingGlucose = GeneratedColumn<double>(
    'fasting_glucose',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _waterLMeta = const VerificationMeta('waterL');
  @override
  late final GeneratedColumn<double> waterL = GeneratedColumn<double>(
    'water_l',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('manual'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    person,
    day,
    steps,
    sleepHours,
    systolic,
    diastolic,
    fastingGlucose,
    waterL,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_metrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyMetric> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('person')) {
      context.handle(
        _personMeta,
        person.isAcceptableOrUnknown(data['person']!, _personMeta),
      );
    } else if (isInserting) {
      context.missing(_personMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('steps')) {
      context.handle(
        _stepsMeta,
        steps.isAcceptableOrUnknown(data['steps']!, _stepsMeta),
      );
    }
    if (data.containsKey('sleep_hours')) {
      context.handle(
        _sleepHoursMeta,
        sleepHours.isAcceptableOrUnknown(data['sleep_hours']!, _sleepHoursMeta),
      );
    }
    if (data.containsKey('systolic')) {
      context.handle(
        _systolicMeta,
        systolic.isAcceptableOrUnknown(data['systolic']!, _systolicMeta),
      );
    }
    if (data.containsKey('diastolic')) {
      context.handle(
        _diastolicMeta,
        diastolic.isAcceptableOrUnknown(data['diastolic']!, _diastolicMeta),
      );
    }
    if (data.containsKey('fasting_glucose')) {
      context.handle(
        _fastingGlucoseMeta,
        fastingGlucose.isAcceptableOrUnknown(
          data['fasting_glucose']!,
          _fastingGlucoseMeta,
        ),
      );
    }
    if (data.containsKey('water_l')) {
      context.handle(
        _waterLMeta,
        waterL.isAcceptableOrUnknown(data['water_l']!, _waterLMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DailyMetric map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyMetric(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      person: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      steps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}steps'],
      ),
      sleepHours: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sleep_hours'],
      ),
      systolic: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}systolic'],
      ),
      diastolic: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}diastolic'],
      ),
      fastingGlucose: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fasting_glucose'],
      ),
      waterL: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}water_l'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $DailyMetricsTable createAlias(String alias) {
    return $DailyMetricsTable(attachedDatabase, alias);
  }
}

class DailyMetric extends DataClass implements Insertable<DailyMetric> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String person;
  final DateTime day;
  final int? steps;
  final double? sleepHours;
  final int? systolic;
  final int? diastolic;
  final double? fastingGlucose;
  final double? waterL;
  final String source;
  const DailyMetric({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.person,
    required this.day,
    this.steps,
    this.sleepHours,
    this.systolic,
    this.diastolic,
    this.fastingGlucose,
    this.waterL,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['person'] = Variable<String>(person);
    map['day'] = Variable<DateTime>(day);
    if (!nullToAbsent || steps != null) {
      map['steps'] = Variable<int>(steps);
    }
    if (!nullToAbsent || sleepHours != null) {
      map['sleep_hours'] = Variable<double>(sleepHours);
    }
    if (!nullToAbsent || systolic != null) {
      map['systolic'] = Variable<int>(systolic);
    }
    if (!nullToAbsent || diastolic != null) {
      map['diastolic'] = Variable<int>(diastolic);
    }
    if (!nullToAbsent || fastingGlucose != null) {
      map['fasting_glucose'] = Variable<double>(fastingGlucose);
    }
    if (!nullToAbsent || waterL != null) {
      map['water_l'] = Variable<double>(waterL);
    }
    map['source'] = Variable<String>(source);
    return map;
  }

  DailyMetricsCompanion toCompanion(bool nullToAbsent) {
    return DailyMetricsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      person: Value(person),
      day: Value(day),
      steps: steps == null && nullToAbsent
          ? const Value.absent()
          : Value(steps),
      sleepHours: sleepHours == null && nullToAbsent
          ? const Value.absent()
          : Value(sleepHours),
      systolic: systolic == null && nullToAbsent
          ? const Value.absent()
          : Value(systolic),
      diastolic: diastolic == null && nullToAbsent
          ? const Value.absent()
          : Value(diastolic),
      fastingGlucose: fastingGlucose == null && nullToAbsent
          ? const Value.absent()
          : Value(fastingGlucose),
      waterL: waterL == null && nullToAbsent
          ? const Value.absent()
          : Value(waterL),
      source: Value(source),
    );
  }

  factory DailyMetric.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyMetric(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      person: serializer.fromJson<String>(json['person']),
      day: serializer.fromJson<DateTime>(json['day']),
      steps: serializer.fromJson<int?>(json['steps']),
      sleepHours: serializer.fromJson<double?>(json['sleepHours']),
      systolic: serializer.fromJson<int?>(json['systolic']),
      diastolic: serializer.fromJson<int?>(json['diastolic']),
      fastingGlucose: serializer.fromJson<double?>(json['fastingGlucose']),
      waterL: serializer.fromJson<double?>(json['waterL']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'person': serializer.toJson<String>(person),
      'day': serializer.toJson<DateTime>(day),
      'steps': serializer.toJson<int?>(steps),
      'sleepHours': serializer.toJson<double?>(sleepHours),
      'systolic': serializer.toJson<int?>(systolic),
      'diastolic': serializer.toJson<int?>(diastolic),
      'fastingGlucose': serializer.toJson<double?>(fastingGlucose),
      'waterL': serializer.toJson<double?>(waterL),
      'source': serializer.toJson<String>(source),
    };
  }

  DailyMetric copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? person,
    DateTime? day,
    Value<int?> steps = const Value.absent(),
    Value<double?> sleepHours = const Value.absent(),
    Value<int?> systolic = const Value.absent(),
    Value<int?> diastolic = const Value.absent(),
    Value<double?> fastingGlucose = const Value.absent(),
    Value<double?> waterL = const Value.absent(),
    String? source,
  }) => DailyMetric(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    person: person ?? this.person,
    day: day ?? this.day,
    steps: steps.present ? steps.value : this.steps,
    sleepHours: sleepHours.present ? sleepHours.value : this.sleepHours,
    systolic: systolic.present ? systolic.value : this.systolic,
    diastolic: diastolic.present ? diastolic.value : this.diastolic,
    fastingGlucose: fastingGlucose.present
        ? fastingGlucose.value
        : this.fastingGlucose,
    waterL: waterL.present ? waterL.value : this.waterL,
    source: source ?? this.source,
  );
  DailyMetric copyWithCompanion(DailyMetricsCompanion data) {
    return DailyMetric(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      person: data.person.present ? data.person.value : this.person,
      day: data.day.present ? data.day.value : this.day,
      steps: data.steps.present ? data.steps.value : this.steps,
      sleepHours: data.sleepHours.present
          ? data.sleepHours.value
          : this.sleepHours,
      systolic: data.systolic.present ? data.systolic.value : this.systolic,
      diastolic: data.diastolic.present ? data.diastolic.value : this.diastolic,
      fastingGlucose: data.fastingGlucose.present
          ? data.fastingGlucose.value
          : this.fastingGlucose,
      waterL: data.waterL.present ? data.waterL.value : this.waterL,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyMetric(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('person: $person, ')
          ..write('day: $day, ')
          ..write('steps: $steps, ')
          ..write('sleepHours: $sleepHours, ')
          ..write('systolic: $systolic, ')
          ..write('diastolic: $diastolic, ')
          ..write('fastingGlucose: $fastingGlucose, ')
          ..write('waterL: $waterL, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    person,
    day,
    steps,
    sleepHours,
    systolic,
    diastolic,
    fastingGlucose,
    waterL,
    source,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyMetric &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.person == this.person &&
          other.day == this.day &&
          other.steps == this.steps &&
          other.sleepHours == this.sleepHours &&
          other.systolic == this.systolic &&
          other.diastolic == this.diastolic &&
          other.fastingGlucose == this.fastingGlucose &&
          other.waterL == this.waterL &&
          other.source == this.source);
}

class DailyMetricsCompanion extends UpdateCompanion<DailyMetric> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> person;
  final Value<DateTime> day;
  final Value<int?> steps;
  final Value<double?> sleepHours;
  final Value<int?> systolic;
  final Value<int?> diastolic;
  final Value<double?> fastingGlucose;
  final Value<double?> waterL;
  final Value<String> source;
  final Value<int> rowid;
  const DailyMetricsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.person = const Value.absent(),
    this.day = const Value.absent(),
    this.steps = const Value.absent(),
    this.sleepHours = const Value.absent(),
    this.systolic = const Value.absent(),
    this.diastolic = const Value.absent(),
    this.fastingGlucose = const Value.absent(),
    this.waterL = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DailyMetricsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String person,
    required DateTime day,
    this.steps = const Value.absent(),
    this.sleepHours = const Value.absent(),
    this.systolic = const Value.absent(),
    this.diastolic = const Value.absent(),
    this.fastingGlucose = const Value.absent(),
    this.waterL = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       person = Value(person),
       day = Value(day);
  static Insertable<DailyMetric> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? person,
    Expression<DateTime>? day,
    Expression<int>? steps,
    Expression<double>? sleepHours,
    Expression<int>? systolic,
    Expression<int>? diastolic,
    Expression<double>? fastingGlucose,
    Expression<double>? waterL,
    Expression<String>? source,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (person != null) 'person': person,
      if (day != null) 'day': day,
      if (steps != null) 'steps': steps,
      if (sleepHours != null) 'sleep_hours': sleepHours,
      if (systolic != null) 'systolic': systolic,
      if (diastolic != null) 'diastolic': diastolic,
      if (fastingGlucose != null) 'fasting_glucose': fastingGlucose,
      if (waterL != null) 'water_l': waterL,
      if (source != null) 'source': source,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DailyMetricsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? person,
    Value<DateTime>? day,
    Value<int?>? steps,
    Value<double?>? sleepHours,
    Value<int?>? systolic,
    Value<int?>? diastolic,
    Value<double?>? fastingGlucose,
    Value<double?>? waterL,
    Value<String>? source,
    Value<int>? rowid,
  }) {
    return DailyMetricsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      person: person ?? this.person,
      day: day ?? this.day,
      steps: steps ?? this.steps,
      sleepHours: sleepHours ?? this.sleepHours,
      systolic: systolic ?? this.systolic,
      diastolic: diastolic ?? this.diastolic,
      fastingGlucose: fastingGlucose ?? this.fastingGlucose,
      waterL: waterL ?? this.waterL,
      source: source ?? this.source,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (person.present) {
      map['person'] = Variable<String>(person.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (steps.present) {
      map['steps'] = Variable<int>(steps.value);
    }
    if (sleepHours.present) {
      map['sleep_hours'] = Variable<double>(sleepHours.value);
    }
    if (systolic.present) {
      map['systolic'] = Variable<int>(systolic.value);
    }
    if (diastolic.present) {
      map['diastolic'] = Variable<int>(diastolic.value);
    }
    if (fastingGlucose.present) {
      map['fasting_glucose'] = Variable<double>(fastingGlucose.value);
    }
    if (waterL.present) {
      map['water_l'] = Variable<double>(waterL.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyMetricsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('person: $person, ')
          ..write('day: $day, ')
          ..write('steps: $steps, ')
          ..write('sleepHours: $sleepHours, ')
          ..write('systolic: $systolic, ')
          ..write('diastolic: $diastolic, ')
          ..write('fastingGlucose: $fastingGlucose, ')
          ..write('waterL: $waterL, ')
          ..write('source: $source, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExercisesTable extends Exercises
    with TableInfo<$ExercisesTable, Exercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameArMeta = const VerificationMeta('nameAr');
  @override
  late final GeneratedColumn<String> nameAr = GeneratedColumn<String>(
    'name_ar',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _muscleMeta = const VerificationMeta('muscle');
  @override
  late final GeneratedColumn<String> muscle = GeneratedColumn<String>(
    'muscle',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _equipmentJsonMeta = const VerificationMeta(
    'equipmentJson',
  );
  @override
  late final GeneratedColumn<String> equipmentJson = GeneratedColumn<String>(
    'equipment_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _homeOkMeta = const VerificationMeta('homeOk');
  @override
  late final GeneratedColumn<bool> homeOk = GeneratedColumn<bool>(
    'home_ok',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("home_ok" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _gymOkMeta = const VerificationMeta('gymOk');
  @override
  late final GeneratedColumn<bool> gymOk = GeneratedColumn<bool>(
    'gym_ok',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("gym_ok" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _lowImpactMeta = const VerificationMeta(
    'lowImpact',
  );
  @override
  late final GeneratedColumn<bool> lowImpact = GeneratedColumn<bool>(
    'low_impact',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("low_impact" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _measureMeta = const VerificationMeta(
    'measure',
  );
  @override
  late final GeneratedColumn<String> measure = GeneratedColumn<String>(
    'measure',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('reps'),
  );
  static const VerificationMeta _cuesMeta = const VerificationMeta('cues');
  @override
  late final GeneratedColumn<String> cues = GeneratedColumn<String>(
    'cues',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _regressionsJsonMeta = const VerificationMeta(
    'regressionsJson',
  );
  @override
  late final GeneratedColumn<String> regressionsJson = GeneratedColumn<String>(
    'regressions_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _progressionsJsonMeta = const VerificationMeta(
    'progressionsJson',
  );
  @override
  late final GeneratedColumn<String> progressionsJson = GeneratedColumn<String>(
    'progressions_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _imageUrlMeta = const VerificationMeta(
    'imageUrl',
  );
  @override
  late final GeneratedColumn<String> imageUrl = GeneratedColumn<String>(
    'image_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    name,
    nameAr,
    muscle,
    equipmentJson,
    homeOk,
    gymOk,
    lowImpact,
    measure,
    cues,
    regressionsJson,
    progressionsJson,
    imageUrl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<Exercise> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('name_ar')) {
      context.handle(
        _nameArMeta,
        nameAr.isAcceptableOrUnknown(data['name_ar']!, _nameArMeta),
      );
    }
    if (data.containsKey('muscle')) {
      context.handle(
        _muscleMeta,
        muscle.isAcceptableOrUnknown(data['muscle']!, _muscleMeta),
      );
    } else if (isInserting) {
      context.missing(_muscleMeta);
    }
    if (data.containsKey('equipment_json')) {
      context.handle(
        _equipmentJsonMeta,
        equipmentJson.isAcceptableOrUnknown(
          data['equipment_json']!,
          _equipmentJsonMeta,
        ),
      );
    }
    if (data.containsKey('home_ok')) {
      context.handle(
        _homeOkMeta,
        homeOk.isAcceptableOrUnknown(data['home_ok']!, _homeOkMeta),
      );
    }
    if (data.containsKey('gym_ok')) {
      context.handle(
        _gymOkMeta,
        gymOk.isAcceptableOrUnknown(data['gym_ok']!, _gymOkMeta),
      );
    }
    if (data.containsKey('low_impact')) {
      context.handle(
        _lowImpactMeta,
        lowImpact.isAcceptableOrUnknown(data['low_impact']!, _lowImpactMeta),
      );
    }
    if (data.containsKey('measure')) {
      context.handle(
        _measureMeta,
        measure.isAcceptableOrUnknown(data['measure']!, _measureMeta),
      );
    }
    if (data.containsKey('cues')) {
      context.handle(
        _cuesMeta,
        cues.isAcceptableOrUnknown(data['cues']!, _cuesMeta),
      );
    }
    if (data.containsKey('regressions_json')) {
      context.handle(
        _regressionsJsonMeta,
        regressionsJson.isAcceptableOrUnknown(
          data['regressions_json']!,
          _regressionsJsonMeta,
        ),
      );
    }
    if (data.containsKey('progressions_json')) {
      context.handle(
        _progressionsJsonMeta,
        progressionsJson.isAcceptableOrUnknown(
          data['progressions_json']!,
          _progressionsJsonMeta,
        ),
      );
    }
    if (data.containsKey('image_url')) {
      context.handle(
        _imageUrlMeta,
        imageUrl.isAcceptableOrUnknown(data['image_url']!, _imageUrlMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Exercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Exercise(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_ar'],
      ),
      muscle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}muscle'],
      )!,
      equipmentJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment_json'],
      )!,
      homeOk: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}home_ok'],
      )!,
      gymOk: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}gym_ok'],
      )!,
      lowImpact: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}low_impact'],
      )!,
      measure: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}measure'],
      )!,
      cues: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cues'],
      ),
      regressionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}regressions_json'],
      )!,
      progressionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}progressions_json'],
      )!,
      imageUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_url'],
      ),
    );
  }

  @override
  $ExercisesTable createAlias(String alias) {
    return $ExercisesTable(attachedDatabase, alias);
  }
}

class Exercise extends DataClass implements Insertable<Exercise> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String name;
  final String? nameAr;

  /// chest | back | legs | glutes | shoulders | arms | core | full_body | cardio | mobility | swim
  final String muscle;

  /// JSON List<String>: bodyweight, dumbbell, band, kettlebell, bench, machine,
  /// cable, barbell, pool, bike, treadmill, rower, elliptical, chair, wall
  final String equipmentJson;
  final bool homeOk;
  final bool gymOk;
  final bool lowImpact;

  /// reps | time | distance
  final String measure;
  final String? cues;

  /// JSON List<String> exercise ids: easier alternatives
  final String regressionsJson;

  /// JSON List<String> exercise ids: harder alternatives
  final String progressionsJson;
  final String? imageUrl;
  const Exercise({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.name,
    this.nameAr,
    required this.muscle,
    required this.equipmentJson,
    required this.homeOk,
    required this.gymOk,
    required this.lowImpact,
    required this.measure,
    this.cues,
    required this.regressionsJson,
    required this.progressionsJson,
    this.imageUrl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || nameAr != null) {
      map['name_ar'] = Variable<String>(nameAr);
    }
    map['muscle'] = Variable<String>(muscle);
    map['equipment_json'] = Variable<String>(equipmentJson);
    map['home_ok'] = Variable<bool>(homeOk);
    map['gym_ok'] = Variable<bool>(gymOk);
    map['low_impact'] = Variable<bool>(lowImpact);
    map['measure'] = Variable<String>(measure);
    if (!nullToAbsent || cues != null) {
      map['cues'] = Variable<String>(cues);
    }
    map['regressions_json'] = Variable<String>(regressionsJson);
    map['progressions_json'] = Variable<String>(progressionsJson);
    if (!nullToAbsent || imageUrl != null) {
      map['image_url'] = Variable<String>(imageUrl);
    }
    return map;
  }

  ExercisesCompanion toCompanion(bool nullToAbsent) {
    return ExercisesCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      name: Value(name),
      nameAr: nameAr == null && nullToAbsent
          ? const Value.absent()
          : Value(nameAr),
      muscle: Value(muscle),
      equipmentJson: Value(equipmentJson),
      homeOk: Value(homeOk),
      gymOk: Value(gymOk),
      lowImpact: Value(lowImpact),
      measure: Value(measure),
      cues: cues == null && nullToAbsent ? const Value.absent() : Value(cues),
      regressionsJson: Value(regressionsJson),
      progressionsJson: Value(progressionsJson),
      imageUrl: imageUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(imageUrl),
    );
  }

  factory Exercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Exercise(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      name: serializer.fromJson<String>(json['name']),
      nameAr: serializer.fromJson<String?>(json['nameAr']),
      muscle: serializer.fromJson<String>(json['muscle']),
      equipmentJson: serializer.fromJson<String>(json['equipmentJson']),
      homeOk: serializer.fromJson<bool>(json['homeOk']),
      gymOk: serializer.fromJson<bool>(json['gymOk']),
      lowImpact: serializer.fromJson<bool>(json['lowImpact']),
      measure: serializer.fromJson<String>(json['measure']),
      cues: serializer.fromJson<String?>(json['cues']),
      regressionsJson: serializer.fromJson<String>(json['regressionsJson']),
      progressionsJson: serializer.fromJson<String>(json['progressionsJson']),
      imageUrl: serializer.fromJson<String?>(json['imageUrl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'name': serializer.toJson<String>(name),
      'nameAr': serializer.toJson<String?>(nameAr),
      'muscle': serializer.toJson<String>(muscle),
      'equipmentJson': serializer.toJson<String>(equipmentJson),
      'homeOk': serializer.toJson<bool>(homeOk),
      'gymOk': serializer.toJson<bool>(gymOk),
      'lowImpact': serializer.toJson<bool>(lowImpact),
      'measure': serializer.toJson<String>(measure),
      'cues': serializer.toJson<String?>(cues),
      'regressionsJson': serializer.toJson<String>(regressionsJson),
      'progressionsJson': serializer.toJson<String>(progressionsJson),
      'imageUrl': serializer.toJson<String?>(imageUrl),
    };
  }

  Exercise copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? name,
    Value<String?> nameAr = const Value.absent(),
    String? muscle,
    String? equipmentJson,
    bool? homeOk,
    bool? gymOk,
    bool? lowImpact,
    String? measure,
    Value<String?> cues = const Value.absent(),
    String? regressionsJson,
    String? progressionsJson,
    Value<String?> imageUrl = const Value.absent(),
  }) => Exercise(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    name: name ?? this.name,
    nameAr: nameAr.present ? nameAr.value : this.nameAr,
    muscle: muscle ?? this.muscle,
    equipmentJson: equipmentJson ?? this.equipmentJson,
    homeOk: homeOk ?? this.homeOk,
    gymOk: gymOk ?? this.gymOk,
    lowImpact: lowImpact ?? this.lowImpact,
    measure: measure ?? this.measure,
    cues: cues.present ? cues.value : this.cues,
    regressionsJson: regressionsJson ?? this.regressionsJson,
    progressionsJson: progressionsJson ?? this.progressionsJson,
    imageUrl: imageUrl.present ? imageUrl.value : this.imageUrl,
  );
  Exercise copyWithCompanion(ExercisesCompanion data) {
    return Exercise(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      name: data.name.present ? data.name.value : this.name,
      nameAr: data.nameAr.present ? data.nameAr.value : this.nameAr,
      muscle: data.muscle.present ? data.muscle.value : this.muscle,
      equipmentJson: data.equipmentJson.present
          ? data.equipmentJson.value
          : this.equipmentJson,
      homeOk: data.homeOk.present ? data.homeOk.value : this.homeOk,
      gymOk: data.gymOk.present ? data.gymOk.value : this.gymOk,
      lowImpact: data.lowImpact.present ? data.lowImpact.value : this.lowImpact,
      measure: data.measure.present ? data.measure.value : this.measure,
      cues: data.cues.present ? data.cues.value : this.cues,
      regressionsJson: data.regressionsJson.present
          ? data.regressionsJson.value
          : this.regressionsJson,
      progressionsJson: data.progressionsJson.present
          ? data.progressionsJson.value
          : this.progressionsJson,
      imageUrl: data.imageUrl.present ? data.imageUrl.value : this.imageUrl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Exercise(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('nameAr: $nameAr, ')
          ..write('muscle: $muscle, ')
          ..write('equipmentJson: $equipmentJson, ')
          ..write('homeOk: $homeOk, ')
          ..write('gymOk: $gymOk, ')
          ..write('lowImpact: $lowImpact, ')
          ..write('measure: $measure, ')
          ..write('cues: $cues, ')
          ..write('regressionsJson: $regressionsJson, ')
          ..write('progressionsJson: $progressionsJson, ')
          ..write('imageUrl: $imageUrl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    name,
    nameAr,
    muscle,
    equipmentJson,
    homeOk,
    gymOk,
    lowImpact,
    measure,
    cues,
    regressionsJson,
    progressionsJson,
    imageUrl,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Exercise &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.name == this.name &&
          other.nameAr == this.nameAr &&
          other.muscle == this.muscle &&
          other.equipmentJson == this.equipmentJson &&
          other.homeOk == this.homeOk &&
          other.gymOk == this.gymOk &&
          other.lowImpact == this.lowImpact &&
          other.measure == this.measure &&
          other.cues == this.cues &&
          other.regressionsJson == this.regressionsJson &&
          other.progressionsJson == this.progressionsJson &&
          other.imageUrl == this.imageUrl);
}

class ExercisesCompanion extends UpdateCompanion<Exercise> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> name;
  final Value<String?> nameAr;
  final Value<String> muscle;
  final Value<String> equipmentJson;
  final Value<bool> homeOk;
  final Value<bool> gymOk;
  final Value<bool> lowImpact;
  final Value<String> measure;
  final Value<String?> cues;
  final Value<String> regressionsJson;
  final Value<String> progressionsJson;
  final Value<String?> imageUrl;
  final Value<int> rowid;
  const ExercisesCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.name = const Value.absent(),
    this.nameAr = const Value.absent(),
    this.muscle = const Value.absent(),
    this.equipmentJson = const Value.absent(),
    this.homeOk = const Value.absent(),
    this.gymOk = const Value.absent(),
    this.lowImpact = const Value.absent(),
    this.measure = const Value.absent(),
    this.cues = const Value.absent(),
    this.regressionsJson = const Value.absent(),
    this.progressionsJson = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExercisesCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String name,
    this.nameAr = const Value.absent(),
    required String muscle,
    this.equipmentJson = const Value.absent(),
    this.homeOk = const Value.absent(),
    this.gymOk = const Value.absent(),
    this.lowImpact = const Value.absent(),
    this.measure = const Value.absent(),
    this.cues = const Value.absent(),
    this.regressionsJson = const Value.absent(),
    this.progressionsJson = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       muscle = Value(muscle);
  static Insertable<Exercise> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? name,
    Expression<String>? nameAr,
    Expression<String>? muscle,
    Expression<String>? equipmentJson,
    Expression<bool>? homeOk,
    Expression<bool>? gymOk,
    Expression<bool>? lowImpact,
    Expression<String>? measure,
    Expression<String>? cues,
    Expression<String>? regressionsJson,
    Expression<String>? progressionsJson,
    Expression<String>? imageUrl,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (name != null) 'name': name,
      if (nameAr != null) 'name_ar': nameAr,
      if (muscle != null) 'muscle': muscle,
      if (equipmentJson != null) 'equipment_json': equipmentJson,
      if (homeOk != null) 'home_ok': homeOk,
      if (gymOk != null) 'gym_ok': gymOk,
      if (lowImpact != null) 'low_impact': lowImpact,
      if (measure != null) 'measure': measure,
      if (cues != null) 'cues': cues,
      if (regressionsJson != null) 'regressions_json': regressionsJson,
      if (progressionsJson != null) 'progressions_json': progressionsJson,
      if (imageUrl != null) 'image_url': imageUrl,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExercisesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? name,
    Value<String?>? nameAr,
    Value<String>? muscle,
    Value<String>? equipmentJson,
    Value<bool>? homeOk,
    Value<bool>? gymOk,
    Value<bool>? lowImpact,
    Value<String>? measure,
    Value<String?>? cues,
    Value<String>? regressionsJson,
    Value<String>? progressionsJson,
    Value<String?>? imageUrl,
    Value<int>? rowid,
  }) {
    return ExercisesCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      name: name ?? this.name,
      nameAr: nameAr ?? this.nameAr,
      muscle: muscle ?? this.muscle,
      equipmentJson: equipmentJson ?? this.equipmentJson,
      homeOk: homeOk ?? this.homeOk,
      gymOk: gymOk ?? this.gymOk,
      lowImpact: lowImpact ?? this.lowImpact,
      measure: measure ?? this.measure,
      cues: cues ?? this.cues,
      regressionsJson: regressionsJson ?? this.regressionsJson,
      progressionsJson: progressionsJson ?? this.progressionsJson,
      imageUrl: imageUrl ?? this.imageUrl,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nameAr.present) {
      map['name_ar'] = Variable<String>(nameAr.value);
    }
    if (muscle.present) {
      map['muscle'] = Variable<String>(muscle.value);
    }
    if (equipmentJson.present) {
      map['equipment_json'] = Variable<String>(equipmentJson.value);
    }
    if (homeOk.present) {
      map['home_ok'] = Variable<bool>(homeOk.value);
    }
    if (gymOk.present) {
      map['gym_ok'] = Variable<bool>(gymOk.value);
    }
    if (lowImpact.present) {
      map['low_impact'] = Variable<bool>(lowImpact.value);
    }
    if (measure.present) {
      map['measure'] = Variable<String>(measure.value);
    }
    if (cues.present) {
      map['cues'] = Variable<String>(cues.value);
    }
    if (regressionsJson.present) {
      map['regressions_json'] = Variable<String>(regressionsJson.value);
    }
    if (progressionsJson.present) {
      map['progressions_json'] = Variable<String>(progressionsJson.value);
    }
    if (imageUrl.present) {
      map['image_url'] = Variable<String>(imageUrl.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExercisesCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('nameAr: $nameAr, ')
          ..write('muscle: $muscle, ')
          ..write('equipmentJson: $equipmentJson, ')
          ..write('homeOk: $homeOk, ')
          ..write('gymOk: $gymOk, ')
          ..write('lowImpact: $lowImpact, ')
          ..write('measure: $measure, ')
          ..write('cues: $cues, ')
          ..write('regressionsJson: $regressionsJson, ')
          ..write('progressionsJson: $progressionsJson, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProgramsTable extends Programs with TableInfo<$ProgramsTable, Program> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgramsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _personMeta = const VerificationMeta('person');
  @override
  late final GeneratedColumn<String> person = GeneratedColumn<String>(
    'person',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('him'),
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _daysJsonMeta = const VerificationMeta(
    'daysJson',
  );
  @override
  late final GeneratedColumn<String> daysJson = GeneratedColumn<String>(
    'days_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
    'active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    name,
    mode,
    person,
    description,
    daysJson,
    active,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'programs';
  @override
  VerificationContext validateIntegrity(
    Insertable<Program> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('person')) {
      context.handle(
        _personMeta,
        person.isAcceptableOrUnknown(data['person']!, _personMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('days_json')) {
      context.handle(
        _daysJsonMeta,
        daysJson.isAcceptableOrUnknown(data['days_json']!, _daysJsonMeta),
      );
    }
    if (data.containsKey('active')) {
      context.handle(
        _activeMeta,
        active.isAcceptableOrUnknown(data['active']!, _activeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Program map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Program(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      person: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      daysJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}days_json'],
      )!,
      active: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active'],
      )!,
    );
  }

  @override
  $ProgramsTable createAlias(String alias) {
    return $ProgramsTable(attachedDatabase, alias);
  }
}

class Program extends DataClass implements Insertable<Program> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String name;

  /// home | gym | swim
  final String mode;
  final String person;
  final String? description;

  /// JSON List<ProgramDay> (see models.dart)
  final String daysJson;
  final bool active;
  const Program({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.name,
    required this.mode,
    required this.person,
    this.description,
    required this.daysJson,
    required this.active,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['name'] = Variable<String>(name);
    map['mode'] = Variable<String>(mode);
    map['person'] = Variable<String>(person);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['days_json'] = Variable<String>(daysJson);
    map['active'] = Variable<bool>(active);
    return map;
  }

  ProgramsCompanion toCompanion(bool nullToAbsent) {
    return ProgramsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      name: Value(name),
      mode: Value(mode),
      person: Value(person),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      daysJson: Value(daysJson),
      active: Value(active),
    );
  }

  factory Program.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Program(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      name: serializer.fromJson<String>(json['name']),
      mode: serializer.fromJson<String>(json['mode']),
      person: serializer.fromJson<String>(json['person']),
      description: serializer.fromJson<String?>(json['description']),
      daysJson: serializer.fromJson<String>(json['daysJson']),
      active: serializer.fromJson<bool>(json['active']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'name': serializer.toJson<String>(name),
      'mode': serializer.toJson<String>(mode),
      'person': serializer.toJson<String>(person),
      'description': serializer.toJson<String?>(description),
      'daysJson': serializer.toJson<String>(daysJson),
      'active': serializer.toJson<bool>(active),
    };
  }

  Program copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? name,
    String? mode,
    String? person,
    Value<String?> description = const Value.absent(),
    String? daysJson,
    bool? active,
  }) => Program(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    name: name ?? this.name,
    mode: mode ?? this.mode,
    person: person ?? this.person,
    description: description.present ? description.value : this.description,
    daysJson: daysJson ?? this.daysJson,
    active: active ?? this.active,
  );
  Program copyWithCompanion(ProgramsCompanion data) {
    return Program(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      name: data.name.present ? data.name.value : this.name,
      mode: data.mode.present ? data.mode.value : this.mode,
      person: data.person.present ? data.person.value : this.person,
      description: data.description.present
          ? data.description.value
          : this.description,
      daysJson: data.daysJson.present ? data.daysJson.value : this.daysJson,
      active: data.active.present ? data.active.value : this.active,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Program(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('mode: $mode, ')
          ..write('person: $person, ')
          ..write('description: $description, ')
          ..write('daysJson: $daysJson, ')
          ..write('active: $active')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    name,
    mode,
    person,
    description,
    daysJson,
    active,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Program &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.name == this.name &&
          other.mode == this.mode &&
          other.person == this.person &&
          other.description == this.description &&
          other.daysJson == this.daysJson &&
          other.active == this.active);
}

class ProgramsCompanion extends UpdateCompanion<Program> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> name;
  final Value<String> mode;
  final Value<String> person;
  final Value<String?> description;
  final Value<String> daysJson;
  final Value<bool> active;
  final Value<int> rowid;
  const ProgramsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.name = const Value.absent(),
    this.mode = const Value.absent(),
    this.person = const Value.absent(),
    this.description = const Value.absent(),
    this.daysJson = const Value.absent(),
    this.active = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgramsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String name,
    required String mode,
    this.person = const Value.absent(),
    this.description = const Value.absent(),
    this.daysJson = const Value.absent(),
    this.active = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       mode = Value(mode);
  static Insertable<Program> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? name,
    Expression<String>? mode,
    Expression<String>? person,
    Expression<String>? description,
    Expression<String>? daysJson,
    Expression<bool>? active,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (name != null) 'name': name,
      if (mode != null) 'mode': mode,
      if (person != null) 'person': person,
      if (description != null) 'description': description,
      if (daysJson != null) 'days_json': daysJson,
      if (active != null) 'active': active,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgramsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? name,
    Value<String>? mode,
    Value<String>? person,
    Value<String?>? description,
    Value<String>? daysJson,
    Value<bool>? active,
    Value<int>? rowid,
  }) {
    return ProgramsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      person: person ?? this.person,
      description: description ?? this.description,
      daysJson: daysJson ?? this.daysJson,
      active: active ?? this.active,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (person.present) {
      map['person'] = Variable<String>(person.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (daysJson.present) {
      map['days_json'] = Variable<String>(daysJson.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgramsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('name: $name, ')
          ..write('mode: $mode, ')
          ..write('person: $person, ')
          ..write('description: $description, ')
          ..write('daysJson: $daysJson, ')
          ..write('active: $active, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutSessionsTable extends WorkoutSessions
    with TableInfo<$WorkoutSessionsTable, WorkoutSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _personMeta = const VerificationMeta('person');
  @override
  late final GeneratedColumn<String> person = GeneratedColumn<String>(
    'person',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _programIdMeta = const VerificationMeta(
    'programId',
  );
  @override
  late final GeneratedColumn<String> programId = GeneratedColumn<String>(
    'program_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dayIndexMeta = const VerificationMeta(
    'dayIndex',
  );
  @override
  late final GeneratedColumn<int> dayIndex = GeneratedColumn<int>(
    'day_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rpeMeta = const VerificationMeta('rpe');
  @override
  late final GeneratedColumn<int> rpe = GeneratedColumn<int>(
    'rpe',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    person,
    startedAt,
    endedAt,
    mode,
    programId,
    dayIndex,
    rpe,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('person')) {
      context.handle(
        _personMeta,
        person.isAcceptableOrUnknown(data['person']!, _personMeta),
      );
    } else if (isInserting) {
      context.missing(_personMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('program_id')) {
      context.handle(
        _programIdMeta,
        programId.isAcceptableOrUnknown(data['program_id']!, _programIdMeta),
      );
    }
    if (data.containsKey('day_index')) {
      context.handle(
        _dayIndexMeta,
        dayIndex.isAcceptableOrUnknown(data['day_index']!, _dayIndexMeta),
      );
    }
    if (data.containsKey('rpe')) {
      context.handle(
        _rpeMeta,
        rpe.isAcceptableOrUnknown(data['rpe']!, _rpeMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      person: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      programId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}program_id'],
      ),
      dayIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day_index'],
      ),
      rpe: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rpe'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $WorkoutSessionsTable createAlias(String alias) {
    return $WorkoutSessionsTable(attachedDatabase, alias);
  }
}

class WorkoutSession extends DataClass implements Insertable<WorkoutSession> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String person;
  final DateTime startedAt;
  final DateTime? endedAt;

  /// home | gym | swim | walk
  final String mode;
  final String? programId;
  final int? dayIndex;
  final int? rpe;
  final String? note;
  const WorkoutSession({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.person,
    required this.startedAt,
    this.endedAt,
    required this.mode,
    this.programId,
    this.dayIndex,
    this.rpe,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['person'] = Variable<String>(person);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['mode'] = Variable<String>(mode);
    if (!nullToAbsent || programId != null) {
      map['program_id'] = Variable<String>(programId);
    }
    if (!nullToAbsent || dayIndex != null) {
      map['day_index'] = Variable<int>(dayIndex);
    }
    if (!nullToAbsent || rpe != null) {
      map['rpe'] = Variable<int>(rpe);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  WorkoutSessionsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutSessionsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      person: Value(person),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      mode: Value(mode),
      programId: programId == null && nullToAbsent
          ? const Value.absent()
          : Value(programId),
      dayIndex: dayIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(dayIndex),
      rpe: rpe == null && nullToAbsent ? const Value.absent() : Value(rpe),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory WorkoutSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutSession(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      person: serializer.fromJson<String>(json['person']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      mode: serializer.fromJson<String>(json['mode']),
      programId: serializer.fromJson<String?>(json['programId']),
      dayIndex: serializer.fromJson<int?>(json['dayIndex']),
      rpe: serializer.fromJson<int?>(json['rpe']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'person': serializer.toJson<String>(person),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'mode': serializer.toJson<String>(mode),
      'programId': serializer.toJson<String?>(programId),
      'dayIndex': serializer.toJson<int?>(dayIndex),
      'rpe': serializer.toJson<int?>(rpe),
      'note': serializer.toJson<String?>(note),
    };
  }

  WorkoutSession copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? person,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    String? mode,
    Value<String?> programId = const Value.absent(),
    Value<int?> dayIndex = const Value.absent(),
    Value<int?> rpe = const Value.absent(),
    Value<String?> note = const Value.absent(),
  }) => WorkoutSession(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    person: person ?? this.person,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    mode: mode ?? this.mode,
    programId: programId.present ? programId.value : this.programId,
    dayIndex: dayIndex.present ? dayIndex.value : this.dayIndex,
    rpe: rpe.present ? rpe.value : this.rpe,
    note: note.present ? note.value : this.note,
  );
  WorkoutSession copyWithCompanion(WorkoutSessionsCompanion data) {
    return WorkoutSession(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      person: data.person.present ? data.person.value : this.person,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      mode: data.mode.present ? data.mode.value : this.mode,
      programId: data.programId.present ? data.programId.value : this.programId,
      dayIndex: data.dayIndex.present ? data.dayIndex.value : this.dayIndex,
      rpe: data.rpe.present ? data.rpe.value : this.rpe,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSession(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('person: $person, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('mode: $mode, ')
          ..write('programId: $programId, ')
          ..write('dayIndex: $dayIndex, ')
          ..write('rpe: $rpe, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    person,
    startedAt,
    endedAt,
    mode,
    programId,
    dayIndex,
    rpe,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutSession &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.person == this.person &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.mode == this.mode &&
          other.programId == this.programId &&
          other.dayIndex == this.dayIndex &&
          other.rpe == this.rpe &&
          other.note == this.note);
}

class WorkoutSessionsCompanion extends UpdateCompanion<WorkoutSession> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> person;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String> mode;
  final Value<String?> programId;
  final Value<int?> dayIndex;
  final Value<int?> rpe;
  final Value<String?> note;
  final Value<int> rowid;
  const WorkoutSessionsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.person = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.mode = const Value.absent(),
    this.programId = const Value.absent(),
    this.dayIndex = const Value.absent(),
    this.rpe = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutSessionsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String person,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    required String mode,
    this.programId = const Value.absent(),
    this.dayIndex = const Value.absent(),
    this.rpe = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       person = Value(person),
       startedAt = Value(startedAt),
       mode = Value(mode);
  static Insertable<WorkoutSession> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? person,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? mode,
    Expression<String>? programId,
    Expression<int>? dayIndex,
    Expression<int>? rpe,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (person != null) 'person': person,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (mode != null) 'mode': mode,
      if (programId != null) 'program_id': programId,
      if (dayIndex != null) 'day_index': dayIndex,
      if (rpe != null) 'rpe': rpe,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutSessionsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? person,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<String>? mode,
    Value<String?>? programId,
    Value<int?>? dayIndex,
    Value<int?>? rpe,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return WorkoutSessionsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      person: person ?? this.person,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      mode: mode ?? this.mode,
      programId: programId ?? this.programId,
      dayIndex: dayIndex ?? this.dayIndex,
      rpe: rpe ?? this.rpe,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (person.present) {
      map['person'] = Variable<String>(person.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (programId.present) {
      map['program_id'] = Variable<String>(programId.value);
    }
    if (dayIndex.present) {
      map['day_index'] = Variable<int>(dayIndex.value);
    }
    if (rpe.present) {
      map['rpe'] = Variable<int>(rpe.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSessionsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('person: $person, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('mode: $mode, ')
          ..write('programId: $programId, ')
          ..write('dayIndex: $dayIndex, ')
          ..write('rpe: $rpe, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutSetsTable extends WorkoutSets
    with TableInfo<$WorkoutSetsTable, WorkoutSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _setIndexMeta = const VerificationMeta(
    'setIndex',
  );
  @override
  late final GeneratedColumn<int> setIndex = GeneratedColumn<int>(
    'set_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repsMeta = const VerificationMeta('reps');
  @override
  late final GeneratedColumn<int> reps = GeneratedColumn<int>(
    'reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
    'weight_kg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rirMeta = const VerificationMeta('rir');
  @override
  late final GeneratedColumn<int> rir = GeneratedColumn<int>(
    'rir',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _secondsMeta = const VerificationMeta(
    'seconds',
  );
  @override
  late final GeneratedColumn<int> seconds = GeneratedColumn<int>(
    'seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metersMeta = const VerificationMeta('meters');
  @override
  late final GeneratedColumn<double> meters = GeneratedColumn<double>(
    'meters',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    sessionId,
    exerciseId,
    setIndex,
    reps,
    weightKg,
    rir,
    seconds,
    meters,
    completed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutSet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('set_index')) {
      context.handle(
        _setIndexMeta,
        setIndex.isAcceptableOrUnknown(data['set_index']!, _setIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_setIndexMeta);
    }
    if (data.containsKey('reps')) {
      context.handle(
        _repsMeta,
        reps.isAcceptableOrUnknown(data['reps']!, _repsMeta),
      );
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    }
    if (data.containsKey('rir')) {
      context.handle(
        _rirMeta,
        rir.isAcceptableOrUnknown(data['rir']!, _rirMeta),
      );
    }
    if (data.containsKey('seconds')) {
      context.handle(
        _secondsMeta,
        seconds.isAcceptableOrUnknown(data['seconds']!, _secondsMeta),
      );
    }
    if (data.containsKey('meters')) {
      context.handle(
        _metersMeta,
        meters.isAcceptableOrUnknown(data['meters']!, _metersMeta),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutSet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      setIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}set_index'],
      )!,
      reps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reps'],
      ),
      weightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_kg'],
      ),
      rir: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rir'],
      ),
      seconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seconds'],
      ),
      meters: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}meters'],
      ),
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
    );
  }

  @override
  $WorkoutSetsTable createAlias(String alias) {
    return $WorkoutSetsTable(attachedDatabase, alias);
  }
}

class WorkoutSet extends DataClass implements Insertable<WorkoutSet> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final String sessionId;
  final String exerciseId;
  final int setIndex;
  final int? reps;
  final double? weightKg;
  final int? rir;
  final int? seconds;
  final double? meters;
  final bool completed;
  const WorkoutSet({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.sessionId,
    required this.exerciseId,
    required this.setIndex,
    this.reps,
    this.weightKg,
    this.rir,
    this.seconds,
    this.meters,
    required this.completed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['session_id'] = Variable<String>(sessionId);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['set_index'] = Variable<int>(setIndex);
    if (!nullToAbsent || reps != null) {
      map['reps'] = Variable<int>(reps);
    }
    if (!nullToAbsent || weightKg != null) {
      map['weight_kg'] = Variable<double>(weightKg);
    }
    if (!nullToAbsent || rir != null) {
      map['rir'] = Variable<int>(rir);
    }
    if (!nullToAbsent || seconds != null) {
      map['seconds'] = Variable<int>(seconds);
    }
    if (!nullToAbsent || meters != null) {
      map['meters'] = Variable<double>(meters);
    }
    map['completed'] = Variable<bool>(completed);
    return map;
  }

  WorkoutSetsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutSetsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      sessionId: Value(sessionId),
      exerciseId: Value(exerciseId),
      setIndex: Value(setIndex),
      reps: reps == null && nullToAbsent ? const Value.absent() : Value(reps),
      weightKg: weightKg == null && nullToAbsent
          ? const Value.absent()
          : Value(weightKg),
      rir: rir == null && nullToAbsent ? const Value.absent() : Value(rir),
      seconds: seconds == null && nullToAbsent
          ? const Value.absent()
          : Value(seconds),
      meters: meters == null && nullToAbsent
          ? const Value.absent()
          : Value(meters),
      completed: Value(completed),
    );
  }

  factory WorkoutSet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutSet(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      setIndex: serializer.fromJson<int>(json['setIndex']),
      reps: serializer.fromJson<int?>(json['reps']),
      weightKg: serializer.fromJson<double?>(json['weightKg']),
      rir: serializer.fromJson<int?>(json['rir']),
      seconds: serializer.fromJson<int?>(json['seconds']),
      meters: serializer.fromJson<double?>(json['meters']),
      completed: serializer.fromJson<bool>(json['completed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'sessionId': serializer.toJson<String>(sessionId),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'setIndex': serializer.toJson<int>(setIndex),
      'reps': serializer.toJson<int?>(reps),
      'weightKg': serializer.toJson<double?>(weightKg),
      'rir': serializer.toJson<int?>(rir),
      'seconds': serializer.toJson<int?>(seconds),
      'meters': serializer.toJson<double?>(meters),
      'completed': serializer.toJson<bool>(completed),
    };
  }

  WorkoutSet copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? sessionId,
    String? exerciseId,
    int? setIndex,
    Value<int?> reps = const Value.absent(),
    Value<double?> weightKg = const Value.absent(),
    Value<int?> rir = const Value.absent(),
    Value<int?> seconds = const Value.absent(),
    Value<double?> meters = const Value.absent(),
    bool? completed,
  }) => WorkoutSet(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    sessionId: sessionId ?? this.sessionId,
    exerciseId: exerciseId ?? this.exerciseId,
    setIndex: setIndex ?? this.setIndex,
    reps: reps.present ? reps.value : this.reps,
    weightKg: weightKg.present ? weightKg.value : this.weightKg,
    rir: rir.present ? rir.value : this.rir,
    seconds: seconds.present ? seconds.value : this.seconds,
    meters: meters.present ? meters.value : this.meters,
    completed: completed ?? this.completed,
  );
  WorkoutSet copyWithCompanion(WorkoutSetsCompanion data) {
    return WorkoutSet(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      setIndex: data.setIndex.present ? data.setIndex.value : this.setIndex,
      reps: data.reps.present ? data.reps.value : this.reps,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      rir: data.rir.present ? data.rir.value : this.rir,
      seconds: data.seconds.present ? data.seconds.value : this.seconds,
      meters: data.meters.present ? data.meters.value : this.meters,
      completed: data.completed.present ? data.completed.value : this.completed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSet(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('sessionId: $sessionId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('setIndex: $setIndex, ')
          ..write('reps: $reps, ')
          ..write('weightKg: $weightKg, ')
          ..write('rir: $rir, ')
          ..write('seconds: $seconds, ')
          ..write('meters: $meters, ')
          ..write('completed: $completed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    sessionId,
    exerciseId,
    setIndex,
    reps,
    weightKg,
    rir,
    seconds,
    meters,
    completed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutSet &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.sessionId == this.sessionId &&
          other.exerciseId == this.exerciseId &&
          other.setIndex == this.setIndex &&
          other.reps == this.reps &&
          other.weightKg == this.weightKg &&
          other.rir == this.rir &&
          other.seconds == this.seconds &&
          other.meters == this.meters &&
          other.completed == this.completed);
}

class WorkoutSetsCompanion extends UpdateCompanion<WorkoutSet> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> sessionId;
  final Value<String> exerciseId;
  final Value<int> setIndex;
  final Value<int?> reps;
  final Value<double?> weightKg;
  final Value<int?> rir;
  final Value<int?> seconds;
  final Value<double?> meters;
  final Value<bool> completed;
  final Value<int> rowid;
  const WorkoutSetsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.setIndex = const Value.absent(),
    this.reps = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.rir = const Value.absent(),
    this.seconds = const Value.absent(),
    this.meters = const Value.absent(),
    this.completed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutSetsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String sessionId,
    required String exerciseId,
    required int setIndex,
    this.reps = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.rir = const Value.absent(),
    this.seconds = const Value.absent(),
    this.meters = const Value.absent(),
    this.completed = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sessionId = Value(sessionId),
       exerciseId = Value(exerciseId),
       setIndex = Value(setIndex);
  static Insertable<WorkoutSet> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? sessionId,
    Expression<String>? exerciseId,
    Expression<int>? setIndex,
    Expression<int>? reps,
    Expression<double>? weightKg,
    Expression<int>? rir,
    Expression<int>? seconds,
    Expression<double>? meters,
    Expression<bool>? completed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (sessionId != null) 'session_id': sessionId,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (setIndex != null) 'set_index': setIndex,
      if (reps != null) 'reps': reps,
      if (weightKg != null) 'weight_kg': weightKg,
      if (rir != null) 'rir': rir,
      if (seconds != null) 'seconds': seconds,
      if (meters != null) 'meters': meters,
      if (completed != null) 'completed': completed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutSetsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? sessionId,
    Value<String>? exerciseId,
    Value<int>? setIndex,
    Value<int?>? reps,
    Value<double?>? weightKg,
    Value<int?>? rir,
    Value<int?>? seconds,
    Value<double?>? meters,
    Value<bool>? completed,
    Value<int>? rowid,
  }) {
    return WorkoutSetsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      sessionId: sessionId ?? this.sessionId,
      exerciseId: exerciseId ?? this.exerciseId,
      setIndex: setIndex ?? this.setIndex,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      rir: rir ?? this.rir,
      seconds: seconds ?? this.seconds,
      meters: meters ?? this.meters,
      completed: completed ?? this.completed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (setIndex.present) {
      map['set_index'] = Variable<int>(setIndex.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (rir.present) {
      map['rir'] = Variable<int>(rir.value);
    }
    if (seconds.present) {
      map['seconds'] = Variable<int>(seconds.value);
    }
    if (meters.present) {
      map['meters'] = Variable<double>(meters.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSetsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('sessionId: $sessionId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('setIndex: $setIndex, ')
          ..write('reps: $reps, ')
          ..write('weightKg: $weightKg, ')
          ..write('rir: $rir, ')
          ..write('seconds: $seconds, ')
          ..write('meters: $meters, ')
          ..write('completed: $completed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ImportJobsTable extends ImportJobs
    with TableInfo<$ImportJobsTable, ImportJob> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImportJobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _inputMeta = const VerificationMeta('input');
  @override
  late final GeneratedColumn<String> input = GeneratedColumn<String>(
    'input',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('queued'),
  );
  static const VerificationMeta _resultJsonMeta = const VerificationMeta(
    'resultJson',
  );
  @override
  late final GeneratedColumn<String> resultJson = GeneratedColumn<String>(
    'result_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    kind,
    input,
    status,
    resultJson,
    error,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'import_jobs';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImportJob> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('input')) {
      context.handle(
        _inputMeta,
        input.isAcceptableOrUnknown(data['input']!, _inputMeta),
      );
    } else if (isInserting) {
      context.missing(_inputMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('result_json')) {
      context.handle(
        _resultJsonMeta,
        resultJson.isAcceptableOrUnknown(data['result_json']!, _resultJsonMeta),
      );
    }
    if (data.containsKey('error')) {
      context.handle(
        _errorMeta,
        error.isAcceptableOrUnknown(data['error']!, _errorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImportJob map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportJob(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      input: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}input'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      resultJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}result_json'],
      ),
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
    );
  }

  @override
  $ImportJobsTable createAlias(String alias) {
    return $ImportJobsTable(attachedDatabase, alias);
  }
}

class ImportJob extends DataClass implements Insertable<ImportJob> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;

  /// url | photo | text | video
  final String kind;
  final String input;

  /// queued | processing | ready | failed | accepted
  final String status;

  /// JSON draft dish (same shape as seed dishes.json entries)
  final String? resultJson;
  final String? error;
  const ImportJob({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.kind,
    required this.input,
    required this.status,
    this.resultJson,
    this.error,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['kind'] = Variable<String>(kind);
    map['input'] = Variable<String>(input);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || resultJson != null) {
      map['result_json'] = Variable<String>(resultJson);
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    return map;
  }

  ImportJobsCompanion toCompanion(bool nullToAbsent) {
    return ImportJobsCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      kind: Value(kind),
      input: Value(input),
      status: Value(status),
      resultJson: resultJson == null && nullToAbsent
          ? const Value.absent()
          : Value(resultJson),
      error: error == null && nullToAbsent
          ? const Value.absent()
          : Value(error),
    );
  }

  factory ImportJob.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportJob(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      kind: serializer.fromJson<String>(json['kind']),
      input: serializer.fromJson<String>(json['input']),
      status: serializer.fromJson<String>(json['status']),
      resultJson: serializer.fromJson<String?>(json['resultJson']),
      error: serializer.fromJson<String?>(json['error']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'kind': serializer.toJson<String>(kind),
      'input': serializer.toJson<String>(input),
      'status': serializer.toJson<String>(status),
      'resultJson': serializer.toJson<String?>(resultJson),
      'error': serializer.toJson<String?>(error),
    };
  }

  ImportJob copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    String? kind,
    String? input,
    String? status,
    Value<String?> resultJson = const Value.absent(),
    Value<String?> error = const Value.absent(),
  }) => ImportJob(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    kind: kind ?? this.kind,
    input: input ?? this.input,
    status: status ?? this.status,
    resultJson: resultJson.present ? resultJson.value : this.resultJson,
    error: error.present ? error.value : this.error,
  );
  ImportJob copyWithCompanion(ImportJobsCompanion data) {
    return ImportJob(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      kind: data.kind.present ? data.kind.value : this.kind,
      input: data.input.present ? data.input.value : this.input,
      status: data.status.present ? data.status.value : this.status,
      resultJson: data.resultJson.present
          ? data.resultJson.value
          : this.resultJson,
      error: data.error.present ? data.error.value : this.error,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportJob(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('kind: $kind, ')
          ..write('input: $input, ')
          ..write('status: $status, ')
          ..write('resultJson: $resultJson, ')
          ..write('error: $error')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    kind,
    input,
    status,
    resultJson,
    error,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportJob &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.kind == this.kind &&
          other.input == this.input &&
          other.status == this.status &&
          other.resultJson == this.resultJson &&
          other.error == this.error);
}

class ImportJobsCompanion extends UpdateCompanion<ImportJob> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<String> kind;
  final Value<String> input;
  final Value<String> status;
  final Value<String?> resultJson;
  final Value<String?> error;
  final Value<int> rowid;
  const ImportJobsCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.kind = const Value.absent(),
    this.input = const Value.absent(),
    this.status = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.error = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ImportJobsCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required String kind,
    required String input,
    this.status = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.error = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       input = Value(input);
  static Insertable<ImportJob> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<String>? kind,
    Expression<String>? input,
    Expression<String>? status,
    Expression<String>? resultJson,
    Expression<String>? error,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (kind != null) 'kind': kind,
      if (input != null) 'input': input,
      if (status != null) 'status': status,
      if (resultJson != null) 'result_json': resultJson,
      if (error != null) 'error': error,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ImportJobsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<String>? kind,
    Value<String>? input,
    Value<String>? status,
    Value<String?>? resultJson,
    Value<String?>? error,
    Value<int>? rowid,
  }) {
    return ImportJobsCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      kind: kind ?? this.kind,
      input: input ?? this.input,
      status: status ?? this.status,
      resultJson: resultJson ?? this.resultJson,
      error: error ?? this.error,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (input.present) {
      map['input'] = Variable<String>(input.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (resultJson.present) {
      map['result_json'] = Variable<String>(resultJson.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImportJobsCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('kind: $kind, ')
          ..write('input: $input, ')
          ..write('status: $status, ')
          ..write('resultJson: $resultJson, ')
          ..write('error: $error, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CoachNotesTable extends CoachNotes
    with TableInfo<$CoachNotesTable, CoachNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CoachNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _weekStartMeta = const VerificationMeta(
    'weekStart',
  );
  @override
  late final GeneratedColumn<DateTime> weekStart = GeneratedColumn<DateTime>(
    'week_start',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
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
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _acceptedMeta = const VerificationMeta(
    'accepted',
  );
  @override
  late final GeneratedColumn<bool> accepted = GeneratedColumn<bool>(
    'accepted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("accepted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    updatedAt,
    deleted,
    weekStart,
    kind,
    title,
    body,
    payloadJson,
    accepted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'coach_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<CoachNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('week_start')) {
      context.handle(
        _weekStartMeta,
        weekStart.isAcceptableOrUnknown(data['week_start']!, _weekStartMeta),
      );
    } else if (isInserting) {
      context.missing(_weekStartMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    if (data.containsKey('accepted')) {
      context.handle(
        _acceptedMeta,
        accepted.isAcceptableOrUnknown(data['accepted']!, _acceptedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CoachNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CoachNote(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      weekStart: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}week_start'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      ),
      accepted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}accepted'],
      )!,
    );
  }

  @override
  $CoachNotesTable createAlias(String alias) {
    return $CoachNotesTable(attachedDatabase, alias);
  }
}

class CoachNote extends DataClass implements Insertable<CoachNote> {
  final String id;
  final DateTime updatedAt;
  final bool deleted;
  final DateTime weekStart;

  /// review | scout | plan_draft
  final String kind;
  final String title;
  final String body;
  final String? payloadJson;
  final bool accepted;
  const CoachNote({
    required this.id,
    required this.updatedAt,
    required this.deleted,
    required this.weekStart,
    required this.kind,
    required this.title,
    required this.body,
    this.payloadJson,
    required this.accepted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['deleted'] = Variable<bool>(deleted);
    map['week_start'] = Variable<DateTime>(weekStart);
    map['kind'] = Variable<String>(kind);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || payloadJson != null) {
      map['payload_json'] = Variable<String>(payloadJson);
    }
    map['accepted'] = Variable<bool>(accepted);
    return map;
  }

  CoachNotesCompanion toCompanion(bool nullToAbsent) {
    return CoachNotesCompanion(
      id: Value(id),
      updatedAt: Value(updatedAt),
      deleted: Value(deleted),
      weekStart: Value(weekStart),
      kind: Value(kind),
      title: Value(title),
      body: Value(body),
      payloadJson: payloadJson == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadJson),
      accepted: Value(accepted),
    );
  }

  factory CoachNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CoachNote(
      id: serializer.fromJson<String>(json['id']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      weekStart: serializer.fromJson<DateTime>(json['weekStart']),
      kind: serializer.fromJson<String>(json['kind']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      payloadJson: serializer.fromJson<String?>(json['payloadJson']),
      accepted: serializer.fromJson<bool>(json['accepted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deleted': serializer.toJson<bool>(deleted),
      'weekStart': serializer.toJson<DateTime>(weekStart),
      'kind': serializer.toJson<String>(kind),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'payloadJson': serializer.toJson<String?>(payloadJson),
      'accepted': serializer.toJson<bool>(accepted),
    };
  }

  CoachNote copyWith({
    String? id,
    DateTime? updatedAt,
    bool? deleted,
    DateTime? weekStart,
    String? kind,
    String? title,
    String? body,
    Value<String?> payloadJson = const Value.absent(),
    bool? accepted,
  }) => CoachNote(
    id: id ?? this.id,
    updatedAt: updatedAt ?? this.updatedAt,
    deleted: deleted ?? this.deleted,
    weekStart: weekStart ?? this.weekStart,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    body: body ?? this.body,
    payloadJson: payloadJson.present ? payloadJson.value : this.payloadJson,
    accepted: accepted ?? this.accepted,
  );
  CoachNote copyWithCompanion(CoachNotesCompanion data) {
    return CoachNote(
      id: data.id.present ? data.id.value : this.id,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      weekStart: data.weekStart.present ? data.weekStart.value : this.weekStart,
      kind: data.kind.present ? data.kind.value : this.kind,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      accepted: data.accepted.present ? data.accepted.value : this.accepted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CoachNote(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('weekStart: $weekStart, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('accepted: $accepted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    deleted,
    weekStart,
    kind,
    title,
    body,
    payloadJson,
    accepted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CoachNote &&
          other.id == this.id &&
          other.updatedAt == this.updatedAt &&
          other.deleted == this.deleted &&
          other.weekStart == this.weekStart &&
          other.kind == this.kind &&
          other.title == this.title &&
          other.body == this.body &&
          other.payloadJson == this.payloadJson &&
          other.accepted == this.accepted);
}

class CoachNotesCompanion extends UpdateCompanion<CoachNote> {
  final Value<String> id;
  final Value<DateTime> updatedAt;
  final Value<bool> deleted;
  final Value<DateTime> weekStart;
  final Value<String> kind;
  final Value<String> title;
  final Value<String> body;
  final Value<String?> payloadJson;
  final Value<bool> accepted;
  final Value<int> rowid;
  const CoachNotesCompanion({
    this.id = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    this.weekStart = const Value.absent(),
    this.kind = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.accepted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CoachNotesCompanion.insert({
    required String id,
    this.updatedAt = const Value.absent(),
    this.deleted = const Value.absent(),
    required DateTime weekStart,
    required String kind,
    required String title,
    required String body,
    this.payloadJson = const Value.absent(),
    this.accepted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       weekStart = Value(weekStart),
       kind = Value(kind),
       title = Value(title),
       body = Value(body);
  static Insertable<CoachNote> custom({
    Expression<String>? id,
    Expression<DateTime>? updatedAt,
    Expression<bool>? deleted,
    Expression<DateTime>? weekStart,
    Expression<String>? kind,
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? payloadJson,
    Expression<bool>? accepted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deleted != null) 'deleted': deleted,
      if (weekStart != null) 'week_start': weekStart,
      if (kind != null) 'kind': kind,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (accepted != null) 'accepted': accepted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CoachNotesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? updatedAt,
    Value<bool>? deleted,
    Value<DateTime>? weekStart,
    Value<String>? kind,
    Value<String>? title,
    Value<String>? body,
    Value<String?>? payloadJson,
    Value<bool>? accepted,
    Value<int>? rowid,
  }) {
    return CoachNotesCompanion(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      weekStart: weekStart ?? this.weekStart,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      body: body ?? this.body,
      payloadJson: payloadJson ?? this.payloadJson,
      accepted: accepted ?? this.accepted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (weekStart.present) {
      map['week_start'] = Variable<DateTime>(weekStart.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (accepted.present) {
      map['accepted'] = Variable<bool>(accepted.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CoachNotesCompanion(')
          ..write('id: $id, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deleted: $deleted, ')
          ..write('weekStart: $weekStart, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('accepted: $accepted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, Setting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Setting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Setting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Setting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class Setting extends DataClass implements Insertable<Setting> {
  final String key;
  final String value;
  const Setting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory Setting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Setting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  Setting copyWith({String? key, String? value}) =>
      Setting(key: key ?? this.key, value: value ?? this.value);
  Setting copyWithCompanion(SettingsCompanion data) {
    return Setting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Setting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Setting && other.key == this.key && other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<Setting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<Setting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OutboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _tableName_Meta = const VerificationMeta(
    'tableName_',
  );
  @override
  late final GeneratedColumn<String> tableName_ = GeneratedColumn<String>(
    'table_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowIdMeta = const VerificationMeta('rowId');
  @override
  late final GeneratedColumn<String> rowId = GeneratedColumn<String>(
    'row_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opMeta = const VerificationMeta('op');
  @override
  late final GeneratedColumn<String> op = GeneratedColumn<String>(
    'op',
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
    seq,
    tableName_,
    rowId,
    op,
    payloadJson,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('table_name')) {
      context.handle(
        _tableName_Meta,
        tableName_.isAcceptableOrUnknown(data['table_name']!, _tableName_Meta),
      );
    } else if (isInserting) {
      context.missing(_tableName_Meta);
    }
    if (data.containsKey('row_id')) {
      context.handle(
        _rowIdMeta,
        rowId.isAcceptableOrUnknown(data['row_id']!, _rowIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rowIdMeta);
    }
    if (data.containsKey('op')) {
      context.handle(_opMeta, op.isAcceptableOrUnknown(data['op']!, _opMeta));
    } else if (isInserting) {
      context.missing(_opMeta);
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
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  OutboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxEntry(
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      tableName_: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}table_name'],
      )!,
      rowId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_id'],
      )!,
      op: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }
}

class OutboxEntry extends DataClass implements Insertable<OutboxEntry> {
  final int seq;
  final String tableName_;
  final String rowId;

  /// upsert | delete
  final String op;
  final String payloadJson;
  final DateTime createdAt;
  const OutboxEntry({
    required this.seq,
    required this.tableName_,
    required this.rowId,
    required this.op,
    required this.payloadJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['table_name'] = Variable<String>(tableName_);
    map['row_id'] = Variable<String>(rowId);
    map['op'] = Variable<String>(op);
    map['payload_json'] = Variable<String>(payloadJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      seq: Value(seq),
      tableName_: Value(tableName_),
      rowId: Value(rowId),
      op: Value(op),
      payloadJson: Value(payloadJson),
      createdAt: Value(createdAt),
    );
  }

  factory OutboxEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxEntry(
      seq: serializer.fromJson<int>(json['seq']),
      tableName_: serializer.fromJson<String>(json['tableName_']),
      rowId: serializer.fromJson<String>(json['rowId']),
      op: serializer.fromJson<String>(json['op']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'tableName_': serializer.toJson<String>(tableName_),
      'rowId': serializer.toJson<String>(rowId),
      'op': serializer.toJson<String>(op),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  OutboxEntry copyWith({
    int? seq,
    String? tableName_,
    String? rowId,
    String? op,
    String? payloadJson,
    DateTime? createdAt,
  }) => OutboxEntry(
    seq: seq ?? this.seq,
    tableName_: tableName_ ?? this.tableName_,
    rowId: rowId ?? this.rowId,
    op: op ?? this.op,
    payloadJson: payloadJson ?? this.payloadJson,
    createdAt: createdAt ?? this.createdAt,
  );
  OutboxEntry copyWithCompanion(OutboxCompanion data) {
    return OutboxEntry(
      seq: data.seq.present ? data.seq.value : this.seq,
      tableName_: data.tableName_.present
          ? data.tableName_.value
          : this.tableName_,
      rowId: data.rowId.present ? data.rowId.value : this.rowId,
      op: data.op.present ? data.op.value : this.op,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxEntry(')
          ..write('seq: $seq, ')
          ..write('tableName_: $tableName_, ')
          ..write('rowId: $rowId, ')
          ..write('op: $op, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(seq, tableName_, rowId, op, payloadJson, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxEntry &&
          other.seq == this.seq &&
          other.tableName_ == this.tableName_ &&
          other.rowId == this.rowId &&
          other.op == this.op &&
          other.payloadJson == this.payloadJson &&
          other.createdAt == this.createdAt);
}

class OutboxCompanion extends UpdateCompanion<OutboxEntry> {
  final Value<int> seq;
  final Value<String> tableName_;
  final Value<String> rowId;
  final Value<String> op;
  final Value<String> payloadJson;
  final Value<DateTime> createdAt;
  const OutboxCompanion({
    this.seq = const Value.absent(),
    this.tableName_ = const Value.absent(),
    this.rowId = const Value.absent(),
    this.op = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  OutboxCompanion.insert({
    this.seq = const Value.absent(),
    required String tableName_,
    required String rowId,
    required String op,
    required String payloadJson,
    this.createdAt = const Value.absent(),
  }) : tableName_ = Value(tableName_),
       rowId = Value(rowId),
       op = Value(op),
       payloadJson = Value(payloadJson);
  static Insertable<OutboxEntry> custom({
    Expression<int>? seq,
    Expression<String>? tableName_,
    Expression<String>? rowId,
    Expression<String>? op,
    Expression<String>? payloadJson,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (tableName_ != null) 'table_name': tableName_,
      if (rowId != null) 'row_id': rowId,
      if (op != null) 'op': op,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  OutboxCompanion copyWith({
    Value<int>? seq,
    Value<String>? tableName_,
    Value<String>? rowId,
    Value<String>? op,
    Value<String>? payloadJson,
    Value<DateTime>? createdAt,
  }) {
    return OutboxCompanion(
      seq: seq ?? this.seq,
      tableName_: tableName_ ?? this.tableName_,
      rowId: rowId ?? this.rowId,
      op: op ?? this.op,
      payloadJson: payloadJson ?? this.payloadJson,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (tableName_.present) {
      map['table_name'] = Variable<String>(tableName_.value);
    }
    if (rowId.present) {
      map['row_id'] = Variable<String>(rowId.value);
    }
    if (op.present) {
      map['op'] = Variable<String>(op.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('seq: $seq, ')
          ..write('tableName_: $tableName_, ')
          ..write('rowId: $rowId, ')
          ..write('op: $op, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $PeopleTable people = $PeopleTable(this);
  late final $IngredientsTable ingredients = $IngredientsTable(this);
  late final $SubstitutionsTable substitutions = $SubstitutionsTable(this);
  late final $ComponentsTable components = $ComponentsTable(this);
  late final $DishesTable dishes = $DishesTable(this);
  late final $PlanEntriesTable planEntries = $PlanEntriesTable(this);
  late final $ShoppingItemsTable shoppingItems = $ShoppingItemsTable(this);
  late final $PantryStocksTable pantryStocks = $PantryStocksTable(this);
  late final $FreezerBagsTable freezerBags = $FreezerBagsTable(this);
  late final $PrepSessionsTable prepSessions = $PrepSessionsTable(this);
  late final $PrepBatchesTable prepBatches = $PrepBatchesTable(this);
  late final $RatingsTable ratings = $RatingsTable(this);
  late final $WeighInsTable weighIns = $WeighInsTable(this);
  late final $DailyMetricsTable dailyMetrics = $DailyMetricsTable(this);
  late final $ExercisesTable exercises = $ExercisesTable(this);
  late final $ProgramsTable programs = $ProgramsTable(this);
  late final $WorkoutSessionsTable workoutSessions = $WorkoutSessionsTable(
    this,
  );
  late final $WorkoutSetsTable workoutSets = $WorkoutSetsTable(this);
  late final $ImportJobsTable importJobs = $ImportJobsTable(this);
  late final $CoachNotesTable coachNotes = $CoachNotesTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    people,
    ingredients,
    substitutions,
    components,
    dishes,
    planEntries,
    shoppingItems,
    pantryStocks,
    freezerBags,
    prepSessions,
    prepBatches,
    ratings,
    weighIns,
    dailyMetrics,
    exercises,
    programs,
    workoutSessions,
    workoutSets,
    importJobs,
    coachNotes,
    settings,
    outbox,
  ];
}

typedef $$PeopleTableCreateCompanionBuilder =
    PeopleCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String name,
      Value<double?> heightCm,
      Value<double?> startKg,
      Value<double?> goalKg,
      Value<int?> kcalMin,
      Value<int?> kcalMax,
      Value<int?> proteinMinG,
      Value<int?> proteinMaxG,
      Value<int?> fiberMinG,
      Value<double> portionFactor,
      Value<String> exclusionsJson,
      Value<bool> ttcSafety,
      Value<int> rowid,
    });
typedef $$PeopleTableUpdateCompanionBuilder =
    PeopleCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> name,
      Value<double?> heightCm,
      Value<double?> startKg,
      Value<double?> goalKg,
      Value<int?> kcalMin,
      Value<int?> kcalMax,
      Value<int?> proteinMinG,
      Value<int?> proteinMaxG,
      Value<int?> fiberMinG,
      Value<double> portionFactor,
      Value<String> exclusionsJson,
      Value<bool> ttcSafety,
      Value<int> rowid,
    });

class $$PeopleTableFilterComposer
    extends Composer<_$AppDatabase, $PeopleTable> {
  $$PeopleTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get heightCm => $composableBuilder(
    column: $table.heightCm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get startKg => $composableBuilder(
    column: $table.startKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get goalKg => $composableBuilder(
    column: $table.goalKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get kcalMin => $composableBuilder(
    column: $table.kcalMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get kcalMax => $composableBuilder(
    column: $table.kcalMax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get proteinMinG => $composableBuilder(
    column: $table.proteinMinG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get proteinMaxG => $composableBuilder(
    column: $table.proteinMaxG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fiberMinG => $composableBuilder(
    column: $table.fiberMinG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get portionFactor => $composableBuilder(
    column: $table.portionFactor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exclusionsJson => $composableBuilder(
    column: $table.exclusionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ttcSafety => $composableBuilder(
    column: $table.ttcSafety,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PeopleTableOrderingComposer
    extends Composer<_$AppDatabase, $PeopleTable> {
  $$PeopleTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get heightCm => $composableBuilder(
    column: $table.heightCm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get startKg => $composableBuilder(
    column: $table.startKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get goalKg => $composableBuilder(
    column: $table.goalKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get kcalMin => $composableBuilder(
    column: $table.kcalMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get kcalMax => $composableBuilder(
    column: $table.kcalMax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get proteinMinG => $composableBuilder(
    column: $table.proteinMinG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get proteinMaxG => $composableBuilder(
    column: $table.proteinMaxG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fiberMinG => $composableBuilder(
    column: $table.fiberMinG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get portionFactor => $composableBuilder(
    column: $table.portionFactor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exclusionsJson => $composableBuilder(
    column: $table.exclusionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ttcSafety => $composableBuilder(
    column: $table.ttcSafety,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PeopleTableAnnotationComposer
    extends Composer<_$AppDatabase, $PeopleTable> {
  $$PeopleTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get heightCm =>
      $composableBuilder(column: $table.heightCm, builder: (column) => column);

  GeneratedColumn<double> get startKg =>
      $composableBuilder(column: $table.startKg, builder: (column) => column);

  GeneratedColumn<double> get goalKg =>
      $composableBuilder(column: $table.goalKg, builder: (column) => column);

  GeneratedColumn<int> get kcalMin =>
      $composableBuilder(column: $table.kcalMin, builder: (column) => column);

  GeneratedColumn<int> get kcalMax =>
      $composableBuilder(column: $table.kcalMax, builder: (column) => column);

  GeneratedColumn<int> get proteinMinG => $composableBuilder(
    column: $table.proteinMinG,
    builder: (column) => column,
  );

  GeneratedColumn<int> get proteinMaxG => $composableBuilder(
    column: $table.proteinMaxG,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fiberMinG =>
      $composableBuilder(column: $table.fiberMinG, builder: (column) => column);

  GeneratedColumn<double> get portionFactor => $composableBuilder(
    column: $table.portionFactor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get exclusionsJson => $composableBuilder(
    column: $table.exclusionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get ttcSafety =>
      $composableBuilder(column: $table.ttcSafety, builder: (column) => column);
}

class $$PeopleTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PeopleTable,
          Person,
          $$PeopleTableFilterComposer,
          $$PeopleTableOrderingComposer,
          $$PeopleTableAnnotationComposer,
          $$PeopleTableCreateCompanionBuilder,
          $$PeopleTableUpdateCompanionBuilder,
          (Person, BaseReferences<_$AppDatabase, $PeopleTable, Person>),
          Person,
          PrefetchHooks Function()
        > {
  $$PeopleTableTableManager(_$AppDatabase db, $PeopleTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeopleTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeopleTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeopleTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double?> heightCm = const Value.absent(),
                Value<double?> startKg = const Value.absent(),
                Value<double?> goalKg = const Value.absent(),
                Value<int?> kcalMin = const Value.absent(),
                Value<int?> kcalMax = const Value.absent(),
                Value<int?> proteinMinG = const Value.absent(),
                Value<int?> proteinMaxG = const Value.absent(),
                Value<int?> fiberMinG = const Value.absent(),
                Value<double> portionFactor = const Value.absent(),
                Value<String> exclusionsJson = const Value.absent(),
                Value<bool> ttcSafety = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeopleCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                heightCm: heightCm,
                startKg: startKg,
                goalKg: goalKg,
                kcalMin: kcalMin,
                kcalMax: kcalMax,
                proteinMinG: proteinMinG,
                proteinMaxG: proteinMaxG,
                fiberMinG: fiberMinG,
                portionFactor: portionFactor,
                exclusionsJson: exclusionsJson,
                ttcSafety: ttcSafety,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String name,
                Value<double?> heightCm = const Value.absent(),
                Value<double?> startKg = const Value.absent(),
                Value<double?> goalKg = const Value.absent(),
                Value<int?> kcalMin = const Value.absent(),
                Value<int?> kcalMax = const Value.absent(),
                Value<int?> proteinMinG = const Value.absent(),
                Value<int?> proteinMaxG = const Value.absent(),
                Value<int?> fiberMinG = const Value.absent(),
                Value<double> portionFactor = const Value.absent(),
                Value<String> exclusionsJson = const Value.absent(),
                Value<bool> ttcSafety = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeopleCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                heightCm: heightCm,
                startKg: startKg,
                goalKg: goalKg,
                kcalMin: kcalMin,
                kcalMax: kcalMax,
                proteinMinG: proteinMinG,
                proteinMaxG: proteinMaxG,
                fiberMinG: fiberMinG,
                portionFactor: portionFactor,
                exclusionsJson: exclusionsJson,
                ttcSafety: ttcSafety,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PeopleTable, Person>(table),
                  BaseReferences<_$AppDatabase, $PeopleTable, Person>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PeopleTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PeopleTable,
      Person,
      $$PeopleTableFilterComposer,
      $$PeopleTableOrderingComposer,
      $$PeopleTableAnnotationComposer,
      $$PeopleTableCreateCompanionBuilder,
      $$PeopleTableUpdateCompanionBuilder,
      (Person, BaseReferences<_$AppDatabase, $PeopleTable, Person>),
      Person,
      PrefetchHooks Function()
    >;
typedef $$IngredientsTableCreateCompanionBuilder =
    IngredientsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String nameEn,
      Value<String?> nameAr,
      required String category,
      Value<String> defaultShop,
      Value<String> unit,
      Value<double?> gramsPerPiece,
      Value<double?> kcal100,
      Value<double?> protein100,
      Value<double?> carbs100,
      Value<double?> fat100,
      Value<double?> fiber100,
      Value<String?> nutritionSource,
      Value<String?> role,
      Value<bool> approved,
      Value<String?> notes,
      Value<String> flagsJson,
      Value<int> rowid,
    });
typedef $$IngredientsTableUpdateCompanionBuilder =
    IngredientsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> nameEn,
      Value<String?> nameAr,
      Value<String> category,
      Value<String> defaultShop,
      Value<String> unit,
      Value<double?> gramsPerPiece,
      Value<double?> kcal100,
      Value<double?> protein100,
      Value<double?> carbs100,
      Value<double?> fat100,
      Value<double?> fiber100,
      Value<String?> nutritionSource,
      Value<String?> role,
      Value<bool> approved,
      Value<String?> notes,
      Value<String> flagsJson,
      Value<int> rowid,
    });

class $$IngredientsTableFilterComposer
    extends Composer<_$AppDatabase, $IngredientsTable> {
  $$IngredientsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameEn => $composableBuilder(
    column: $table.nameEn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultShop => $composableBuilder(
    column: $table.defaultShop,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get gramsPerPiece => $composableBuilder(
    column: $table.gramsPerPiece,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get kcal100 => $composableBuilder(
    column: $table.kcal100,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get protein100 => $composableBuilder(
    column: $table.protein100,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get carbs100 => $composableBuilder(
    column: $table.carbs100,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fat100 => $composableBuilder(
    column: $table.fat100,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fiber100 => $composableBuilder(
    column: $table.fiber100,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nutritionSource => $composableBuilder(
    column: $table.nutritionSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get approved => $composableBuilder(
    column: $table.approved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get flagsJson => $composableBuilder(
    column: $table.flagsJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$IngredientsTableOrderingComposer
    extends Composer<_$AppDatabase, $IngredientsTable> {
  $$IngredientsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameEn => $composableBuilder(
    column: $table.nameEn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultShop => $composableBuilder(
    column: $table.defaultShop,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get gramsPerPiece => $composableBuilder(
    column: $table.gramsPerPiece,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get kcal100 => $composableBuilder(
    column: $table.kcal100,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get protein100 => $composableBuilder(
    column: $table.protein100,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get carbs100 => $composableBuilder(
    column: $table.carbs100,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fat100 => $composableBuilder(
    column: $table.fat100,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fiber100 => $composableBuilder(
    column: $table.fiber100,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nutritionSource => $composableBuilder(
    column: $table.nutritionSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get approved => $composableBuilder(
    column: $table.approved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get flagsJson => $composableBuilder(
    column: $table.flagsJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$IngredientsTableAnnotationComposer
    extends Composer<_$AppDatabase, $IngredientsTable> {
  $$IngredientsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get nameEn =>
      $composableBuilder(column: $table.nameEn, builder: (column) => column);

  GeneratedColumn<String> get nameAr =>
      $composableBuilder(column: $table.nameAr, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get defaultShop => $composableBuilder(
    column: $table.defaultShop,
    builder: (column) => column,
  );

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<double> get gramsPerPiece => $composableBuilder(
    column: $table.gramsPerPiece,
    builder: (column) => column,
  );

  GeneratedColumn<double> get kcal100 =>
      $composableBuilder(column: $table.kcal100, builder: (column) => column);

  GeneratedColumn<double> get protein100 => $composableBuilder(
    column: $table.protein100,
    builder: (column) => column,
  );

  GeneratedColumn<double> get carbs100 =>
      $composableBuilder(column: $table.carbs100, builder: (column) => column);

  GeneratedColumn<double> get fat100 =>
      $composableBuilder(column: $table.fat100, builder: (column) => column);

  GeneratedColumn<double> get fiber100 =>
      $composableBuilder(column: $table.fiber100, builder: (column) => column);

  GeneratedColumn<String> get nutritionSource => $composableBuilder(
    column: $table.nutritionSource,
    builder: (column) => column,
  );

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<bool> get approved =>
      $composableBuilder(column: $table.approved, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get flagsJson =>
      $composableBuilder(column: $table.flagsJson, builder: (column) => column);
}

class $$IngredientsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $IngredientsTable,
          Ingredient,
          $$IngredientsTableFilterComposer,
          $$IngredientsTableOrderingComposer,
          $$IngredientsTableAnnotationComposer,
          $$IngredientsTableCreateCompanionBuilder,
          $$IngredientsTableUpdateCompanionBuilder,
          (
            Ingredient,
            BaseReferences<_$AppDatabase, $IngredientsTable, Ingredient>,
          ),
          Ingredient,
          PrefetchHooks Function()
        > {
  $$IngredientsTableTableManager(_$AppDatabase db, $IngredientsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$IngredientsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$IngredientsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$IngredientsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> nameEn = const Value.absent(),
                Value<String?> nameAr = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> defaultShop = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<double?> gramsPerPiece = const Value.absent(),
                Value<double?> kcal100 = const Value.absent(),
                Value<double?> protein100 = const Value.absent(),
                Value<double?> carbs100 = const Value.absent(),
                Value<double?> fat100 = const Value.absent(),
                Value<double?> fiber100 = const Value.absent(),
                Value<String?> nutritionSource = const Value.absent(),
                Value<String?> role = const Value.absent(),
                Value<bool> approved = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> flagsJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IngredientsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                nameEn: nameEn,
                nameAr: nameAr,
                category: category,
                defaultShop: defaultShop,
                unit: unit,
                gramsPerPiece: gramsPerPiece,
                kcal100: kcal100,
                protein100: protein100,
                carbs100: carbs100,
                fat100: fat100,
                fiber100: fiber100,
                nutritionSource: nutritionSource,
                role: role,
                approved: approved,
                notes: notes,
                flagsJson: flagsJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String nameEn,
                Value<String?> nameAr = const Value.absent(),
                required String category,
                Value<String> defaultShop = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<double?> gramsPerPiece = const Value.absent(),
                Value<double?> kcal100 = const Value.absent(),
                Value<double?> protein100 = const Value.absent(),
                Value<double?> carbs100 = const Value.absent(),
                Value<double?> fat100 = const Value.absent(),
                Value<double?> fiber100 = const Value.absent(),
                Value<String?> nutritionSource = const Value.absent(),
                Value<String?> role = const Value.absent(),
                Value<bool> approved = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> flagsJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IngredientsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                nameEn: nameEn,
                nameAr: nameAr,
                category: category,
                defaultShop: defaultShop,
                unit: unit,
                gramsPerPiece: gramsPerPiece,
                kcal100: kcal100,
                protein100: protein100,
                carbs100: carbs100,
                fat100: fat100,
                fiber100: fiber100,
                nutritionSource: nutritionSource,
                role: role,
                approved: approved,
                notes: notes,
                flagsJson: flagsJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$IngredientsTable, Ingredient>(table),
                  BaseReferences<_$AppDatabase, $IngredientsTable, Ingredient>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$IngredientsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $IngredientsTable,
      Ingredient,
      $$IngredientsTableFilterComposer,
      $$IngredientsTableOrderingComposer,
      $$IngredientsTableAnnotationComposer,
      $$IngredientsTableCreateCompanionBuilder,
      $$IngredientsTableUpdateCompanionBuilder,
      (
        Ingredient,
        BaseReferences<_$AppDatabase, $IngredientsTable, Ingredient>,
      ),
      Ingredient,
      PrefetchHooks Function()
    >;
typedef $$SubstitutionsTableCreateCompanionBuilder =
    SubstitutionsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String fromName,
      required String toName,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$SubstitutionsTableUpdateCompanionBuilder =
    SubstitutionsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> fromName,
      Value<String> toName,
      Value<String?> note,
      Value<int> rowid,
    });

class $$SubstitutionsTableFilterComposer
    extends Composer<_$AppDatabase, $SubstitutionsTable> {
  $$SubstitutionsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fromName => $composableBuilder(
    column: $table.fromName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get toName => $composableBuilder(
    column: $table.toName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SubstitutionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SubstitutionsTable> {
  $$SubstitutionsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fromName => $composableBuilder(
    column: $table.fromName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get toName => $composableBuilder(
    column: $table.toName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SubstitutionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubstitutionsTable> {
  $$SubstitutionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get fromName =>
      $composableBuilder(column: $table.fromName, builder: (column) => column);

  GeneratedColumn<String> get toName =>
      $composableBuilder(column: $table.toName, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$SubstitutionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubstitutionsTable,
          Substitution,
          $$SubstitutionsTableFilterComposer,
          $$SubstitutionsTableOrderingComposer,
          $$SubstitutionsTableAnnotationComposer,
          $$SubstitutionsTableCreateCompanionBuilder,
          $$SubstitutionsTableUpdateCompanionBuilder,
          (
            Substitution,
            BaseReferences<_$AppDatabase, $SubstitutionsTable, Substitution>,
          ),
          Substitution,
          PrefetchHooks Function()
        > {
  $$SubstitutionsTableTableManager(_$AppDatabase db, $SubstitutionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubstitutionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubstitutionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SubstitutionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> fromName = const Value.absent(),
                Value<String> toName = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubstitutionsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                fromName: fromName,
                toName: toName,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String fromName,
                required String toName,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubstitutionsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                fromName: fromName,
                toName: toName,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SubstitutionsTable, Substitution>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SubstitutionsTable,
                    Substitution
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SubstitutionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubstitutionsTable,
      Substitution,
      $$SubstitutionsTableFilterComposer,
      $$SubstitutionsTableOrderingComposer,
      $$SubstitutionsTableAnnotationComposer,
      $$SubstitutionsTableCreateCompanionBuilder,
      $$SubstitutionsTableUpdateCompanionBuilder,
      (
        Substitution,
        BaseReferences<_$AppDatabase, $SubstitutionsTable, Substitution>,
      ),
      Substitution,
      PrefetchHooks Function()
    >;
typedef $$ComponentsTableCreateCompanionBuilder =
    ComponentsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String name,
      Value<String?> nameAr,
      required String role,
      Value<String> ingredientsJson,
      Value<String> stepsJson,
      Value<int?> keepsDays,
      Value<bool> freezable,
      Value<int> heat,
      Value<String?> notes,
      Value<int?> freezerDays,
      Value<double?> yieldQty,
      Value<String?> yieldUnit,
      Value<String?> finishJson,
      Value<String?> prepJson,
      Value<int> rowid,
    });
typedef $$ComponentsTableUpdateCompanionBuilder =
    ComponentsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> name,
      Value<String?> nameAr,
      Value<String> role,
      Value<String> ingredientsJson,
      Value<String> stepsJson,
      Value<int?> keepsDays,
      Value<bool> freezable,
      Value<int> heat,
      Value<String?> notes,
      Value<int?> freezerDays,
      Value<double?> yieldQty,
      Value<String?> yieldUnit,
      Value<String?> finishJson,
      Value<String?> prepJson,
      Value<int> rowid,
    });

class $$ComponentsTableFilterComposer
    extends Composer<_$AppDatabase, $ComponentsTable> {
  $$ComponentsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ingredientsJson => $composableBuilder(
    column: $table.ingredientsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get keepsDays => $composableBuilder(
    column: $table.keepsDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get freezable => $composableBuilder(
    column: $table.freezable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heat => $composableBuilder(
    column: $table.heat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get freezerDays => $composableBuilder(
    column: $table.freezerDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get yieldQty => $composableBuilder(
    column: $table.yieldQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get yieldUnit => $composableBuilder(
    column: $table.yieldUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get finishJson => $composableBuilder(
    column: $table.finishJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prepJson => $composableBuilder(
    column: $table.prepJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ComponentsTableOrderingComposer
    extends Composer<_$AppDatabase, $ComponentsTable> {
  $$ComponentsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ingredientsJson => $composableBuilder(
    column: $table.ingredientsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get keepsDays => $composableBuilder(
    column: $table.keepsDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get freezable => $composableBuilder(
    column: $table.freezable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heat => $composableBuilder(
    column: $table.heat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get freezerDays => $composableBuilder(
    column: $table.freezerDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get yieldQty => $composableBuilder(
    column: $table.yieldQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get yieldUnit => $composableBuilder(
    column: $table.yieldUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get finishJson => $composableBuilder(
    column: $table.finishJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prepJson => $composableBuilder(
    column: $table.prepJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ComponentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ComponentsTable> {
  $$ComponentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nameAr =>
      $composableBuilder(column: $table.nameAr, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get ingredientsJson => $composableBuilder(
    column: $table.ingredientsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stepsJson =>
      $composableBuilder(column: $table.stepsJson, builder: (column) => column);

  GeneratedColumn<int> get keepsDays =>
      $composableBuilder(column: $table.keepsDays, builder: (column) => column);

  GeneratedColumn<bool> get freezable =>
      $composableBuilder(column: $table.freezable, builder: (column) => column);

  GeneratedColumn<int> get heat =>
      $composableBuilder(column: $table.heat, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get freezerDays => $composableBuilder(
    column: $table.freezerDays,
    builder: (column) => column,
  );

  GeneratedColumn<double> get yieldQty =>
      $composableBuilder(column: $table.yieldQty, builder: (column) => column);

  GeneratedColumn<String> get yieldUnit =>
      $composableBuilder(column: $table.yieldUnit, builder: (column) => column);

  GeneratedColumn<String> get finishJson => $composableBuilder(
    column: $table.finishJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get prepJson =>
      $composableBuilder(column: $table.prepJson, builder: (column) => column);
}

class $$ComponentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ComponentsTable,
          Component,
          $$ComponentsTableFilterComposer,
          $$ComponentsTableOrderingComposer,
          $$ComponentsTableAnnotationComposer,
          $$ComponentsTableCreateCompanionBuilder,
          $$ComponentsTableUpdateCompanionBuilder,
          (
            Component,
            BaseReferences<_$AppDatabase, $ComponentsTable, Component>,
          ),
          Component,
          PrefetchHooks Function()
        > {
  $$ComponentsTableTableManager(_$AppDatabase db, $ComponentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ComponentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ComponentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ComponentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> nameAr = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<String> ingredientsJson = const Value.absent(),
                Value<String> stepsJson = const Value.absent(),
                Value<int?> keepsDays = const Value.absent(),
                Value<bool> freezable = const Value.absent(),
                Value<int> heat = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int?> freezerDays = const Value.absent(),
                Value<double?> yieldQty = const Value.absent(),
                Value<String?> yieldUnit = const Value.absent(),
                Value<String?> finishJson = const Value.absent(),
                Value<String?> prepJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ComponentsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                nameAr: nameAr,
                role: role,
                ingredientsJson: ingredientsJson,
                stepsJson: stepsJson,
                keepsDays: keepsDays,
                freezable: freezable,
                heat: heat,
                notes: notes,
                freezerDays: freezerDays,
                yieldQty: yieldQty,
                yieldUnit: yieldUnit,
                finishJson: finishJson,
                prepJson: prepJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String name,
                Value<String?> nameAr = const Value.absent(),
                required String role,
                Value<String> ingredientsJson = const Value.absent(),
                Value<String> stepsJson = const Value.absent(),
                Value<int?> keepsDays = const Value.absent(),
                Value<bool> freezable = const Value.absent(),
                Value<int> heat = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int?> freezerDays = const Value.absent(),
                Value<double?> yieldQty = const Value.absent(),
                Value<String?> yieldUnit = const Value.absent(),
                Value<String?> finishJson = const Value.absent(),
                Value<String?> prepJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ComponentsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                nameAr: nameAr,
                role: role,
                ingredientsJson: ingredientsJson,
                stepsJson: stepsJson,
                keepsDays: keepsDays,
                freezable: freezable,
                heat: heat,
                notes: notes,
                freezerDays: freezerDays,
                yieldQty: yieldQty,
                yieldUnit: yieldUnit,
                finishJson: finishJson,
                prepJson: prepJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ComponentsTable, Component>(table),
                  BaseReferences<_$AppDatabase, $ComponentsTable, Component>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ComponentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ComponentsTable,
      Component,
      $$ComponentsTableFilterComposer,
      $$ComponentsTableOrderingComposer,
      $$ComponentsTableAnnotationComposer,
      $$ComponentsTableCreateCompanionBuilder,
      $$ComponentsTableUpdateCompanionBuilder,
      (Component, BaseReferences<_$AppDatabase, $ComponentsTable, Component>),
      Component,
      PrefetchHooks Function()
    >;
typedef $$DishesTableCreateCompanionBuilder =
    DishesCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String name,
      Value<String?> nameAr,
      required String mealType,
      Value<String?> proteinType,
      Value<String?> tradition,
      Value<int> heat,
      Value<String> difficulty,
      Value<int?> activeMin,
      Value<int?> totalMin,
      Value<String> status,
      Value<String> source,
      Value<String?> sourceUrl,
      Value<String?> equipment,
      Value<String?> summary,
      Value<String> componentsJson,
      Value<String> ingredientsJson,
      Value<String> stepsJson,
      Value<String> prepTasksJson,
      Value<String> freezerJson,
      Value<String> safetyJson,
      Value<String?> splitNote,
      Value<String?> carbSide,
      Value<double?> kcalPerPortion,
      Value<double?> proteinPerPortion,
      Value<double?> carbsPerPortion,
      Value<double?> fiberPerPortion,
      Value<String?> costNote,
      Value<String?> photoUrl,
      Value<String> tagsJson,
      Value<String?> tweakNotes,
      Value<String?> serviceJson,
      Value<int> rowid,
    });
typedef $$DishesTableUpdateCompanionBuilder =
    DishesCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> name,
      Value<String?> nameAr,
      Value<String> mealType,
      Value<String?> proteinType,
      Value<String?> tradition,
      Value<int> heat,
      Value<String> difficulty,
      Value<int?> activeMin,
      Value<int?> totalMin,
      Value<String> status,
      Value<String> source,
      Value<String?> sourceUrl,
      Value<String?> equipment,
      Value<String?> summary,
      Value<String> componentsJson,
      Value<String> ingredientsJson,
      Value<String> stepsJson,
      Value<String> prepTasksJson,
      Value<String> freezerJson,
      Value<String> safetyJson,
      Value<String?> splitNote,
      Value<String?> carbSide,
      Value<double?> kcalPerPortion,
      Value<double?> proteinPerPortion,
      Value<double?> carbsPerPortion,
      Value<double?> fiberPerPortion,
      Value<String?> costNote,
      Value<String?> photoUrl,
      Value<String> tagsJson,
      Value<String?> tweakNotes,
      Value<String?> serviceJson,
      Value<int> rowid,
    });

class $$DishesTableFilterComposer
    extends Composer<_$AppDatabase, $DishesTable> {
  $$DishesTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mealType => $composableBuilder(
    column: $table.mealType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get proteinType => $composableBuilder(
    column: $table.proteinType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tradition => $composableBuilder(
    column: $table.tradition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heat => $composableBuilder(
    column: $table.heat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeMin => $composableBuilder(
    column: $table.activeMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalMin => $composableBuilder(
    column: $table.totalMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipment => $composableBuilder(
    column: $table.equipment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get componentsJson => $composableBuilder(
    column: $table.componentsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ingredientsJson => $composableBuilder(
    column: $table.ingredientsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prepTasksJson => $composableBuilder(
    column: $table.prepTasksJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get freezerJson => $composableBuilder(
    column: $table.freezerJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get safetyJson => $composableBuilder(
    column: $table.safetyJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get splitNote => $composableBuilder(
    column: $table.splitNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get carbSide => $composableBuilder(
    column: $table.carbSide,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get kcalPerPortion => $composableBuilder(
    column: $table.kcalPerPortion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get proteinPerPortion => $composableBuilder(
    column: $table.proteinPerPortion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get carbsPerPortion => $composableBuilder(
    column: $table.carbsPerPortion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fiberPerPortion => $composableBuilder(
    column: $table.fiberPerPortion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get costNote => $composableBuilder(
    column: $table.costNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get photoUrl => $composableBuilder(
    column: $table.photoUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tagsJson => $composableBuilder(
    column: $table.tagsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tweakNotes => $composableBuilder(
    column: $table.tweakNotes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serviceJson => $composableBuilder(
    column: $table.serviceJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DishesTableOrderingComposer
    extends Composer<_$AppDatabase, $DishesTable> {
  $$DishesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mealType => $composableBuilder(
    column: $table.mealType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get proteinType => $composableBuilder(
    column: $table.proteinType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tradition => $composableBuilder(
    column: $table.tradition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heat => $composableBuilder(
    column: $table.heat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeMin => $composableBuilder(
    column: $table.activeMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalMin => $composableBuilder(
    column: $table.totalMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipment => $composableBuilder(
    column: $table.equipment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get componentsJson => $composableBuilder(
    column: $table.componentsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ingredientsJson => $composableBuilder(
    column: $table.ingredientsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prepTasksJson => $composableBuilder(
    column: $table.prepTasksJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get freezerJson => $composableBuilder(
    column: $table.freezerJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get safetyJson => $composableBuilder(
    column: $table.safetyJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get splitNote => $composableBuilder(
    column: $table.splitNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get carbSide => $composableBuilder(
    column: $table.carbSide,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get kcalPerPortion => $composableBuilder(
    column: $table.kcalPerPortion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get proteinPerPortion => $composableBuilder(
    column: $table.proteinPerPortion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get carbsPerPortion => $composableBuilder(
    column: $table.carbsPerPortion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fiberPerPortion => $composableBuilder(
    column: $table.fiberPerPortion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get costNote => $composableBuilder(
    column: $table.costNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoUrl => $composableBuilder(
    column: $table.photoUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tagsJson => $composableBuilder(
    column: $table.tagsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tweakNotes => $composableBuilder(
    column: $table.tweakNotes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serviceJson => $composableBuilder(
    column: $table.serviceJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DishesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DishesTable> {
  $$DishesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nameAr =>
      $composableBuilder(column: $table.nameAr, builder: (column) => column);

  GeneratedColumn<String> get mealType =>
      $composableBuilder(column: $table.mealType, builder: (column) => column);

  GeneratedColumn<String> get proteinType => $composableBuilder(
    column: $table.proteinType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tradition =>
      $composableBuilder(column: $table.tradition, builder: (column) => column);

  GeneratedColumn<int> get heat =>
      $composableBuilder(column: $table.heat, builder: (column) => column);

  GeneratedColumn<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeMin =>
      $composableBuilder(column: $table.activeMin, builder: (column) => column);

  GeneratedColumn<int> get totalMin =>
      $composableBuilder(column: $table.totalMin, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get equipment =>
      $composableBuilder(column: $table.equipment, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get componentsJson => $composableBuilder(
    column: $table.componentsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ingredientsJson => $composableBuilder(
    column: $table.ingredientsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stepsJson =>
      $composableBuilder(column: $table.stepsJson, builder: (column) => column);

  GeneratedColumn<String> get prepTasksJson => $composableBuilder(
    column: $table.prepTasksJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get freezerJson => $composableBuilder(
    column: $table.freezerJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get safetyJson => $composableBuilder(
    column: $table.safetyJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get splitNote =>
      $composableBuilder(column: $table.splitNote, builder: (column) => column);

  GeneratedColumn<String> get carbSide =>
      $composableBuilder(column: $table.carbSide, builder: (column) => column);

  GeneratedColumn<double> get kcalPerPortion => $composableBuilder(
    column: $table.kcalPerPortion,
    builder: (column) => column,
  );

  GeneratedColumn<double> get proteinPerPortion => $composableBuilder(
    column: $table.proteinPerPortion,
    builder: (column) => column,
  );

  GeneratedColumn<double> get carbsPerPortion => $composableBuilder(
    column: $table.carbsPerPortion,
    builder: (column) => column,
  );

  GeneratedColumn<double> get fiberPerPortion => $composableBuilder(
    column: $table.fiberPerPortion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get costNote =>
      $composableBuilder(column: $table.costNote, builder: (column) => column);

  GeneratedColumn<String> get photoUrl =>
      $composableBuilder(column: $table.photoUrl, builder: (column) => column);

  GeneratedColumn<String> get tagsJson =>
      $composableBuilder(column: $table.tagsJson, builder: (column) => column);

  GeneratedColumn<String> get tweakNotes => $composableBuilder(
    column: $table.tweakNotes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serviceJson => $composableBuilder(
    column: $table.serviceJson,
    builder: (column) => column,
  );
}

class $$DishesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DishesTable,
          Dish,
          $$DishesTableFilterComposer,
          $$DishesTableOrderingComposer,
          $$DishesTableAnnotationComposer,
          $$DishesTableCreateCompanionBuilder,
          $$DishesTableUpdateCompanionBuilder,
          (Dish, BaseReferences<_$AppDatabase, $DishesTable, Dish>),
          Dish,
          PrefetchHooks Function()
        > {
  $$DishesTableTableManager(_$AppDatabase db, $DishesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DishesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DishesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DishesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> nameAr = const Value.absent(),
                Value<String> mealType = const Value.absent(),
                Value<String?> proteinType = const Value.absent(),
                Value<String?> tradition = const Value.absent(),
                Value<int> heat = const Value.absent(),
                Value<String> difficulty = const Value.absent(),
                Value<int?> activeMin = const Value.absent(),
                Value<int?> totalMin = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<String?> equipment = const Value.absent(),
                Value<String?> summary = const Value.absent(),
                Value<String> componentsJson = const Value.absent(),
                Value<String> ingredientsJson = const Value.absent(),
                Value<String> stepsJson = const Value.absent(),
                Value<String> prepTasksJson = const Value.absent(),
                Value<String> freezerJson = const Value.absent(),
                Value<String> safetyJson = const Value.absent(),
                Value<String?> splitNote = const Value.absent(),
                Value<String?> carbSide = const Value.absent(),
                Value<double?> kcalPerPortion = const Value.absent(),
                Value<double?> proteinPerPortion = const Value.absent(),
                Value<double?> carbsPerPortion = const Value.absent(),
                Value<double?> fiberPerPortion = const Value.absent(),
                Value<String?> costNote = const Value.absent(),
                Value<String?> photoUrl = const Value.absent(),
                Value<String> tagsJson = const Value.absent(),
                Value<String?> tweakNotes = const Value.absent(),
                Value<String?> serviceJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DishesCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                nameAr: nameAr,
                mealType: mealType,
                proteinType: proteinType,
                tradition: tradition,
                heat: heat,
                difficulty: difficulty,
                activeMin: activeMin,
                totalMin: totalMin,
                status: status,
                source: source,
                sourceUrl: sourceUrl,
                equipment: equipment,
                summary: summary,
                componentsJson: componentsJson,
                ingredientsJson: ingredientsJson,
                stepsJson: stepsJson,
                prepTasksJson: prepTasksJson,
                freezerJson: freezerJson,
                safetyJson: safetyJson,
                splitNote: splitNote,
                carbSide: carbSide,
                kcalPerPortion: kcalPerPortion,
                proteinPerPortion: proteinPerPortion,
                carbsPerPortion: carbsPerPortion,
                fiberPerPortion: fiberPerPortion,
                costNote: costNote,
                photoUrl: photoUrl,
                tagsJson: tagsJson,
                tweakNotes: tweakNotes,
                serviceJson: serviceJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String name,
                Value<String?> nameAr = const Value.absent(),
                required String mealType,
                Value<String?> proteinType = const Value.absent(),
                Value<String?> tradition = const Value.absent(),
                Value<int> heat = const Value.absent(),
                Value<String> difficulty = const Value.absent(),
                Value<int?> activeMin = const Value.absent(),
                Value<int?> totalMin = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<String?> equipment = const Value.absent(),
                Value<String?> summary = const Value.absent(),
                Value<String> componentsJson = const Value.absent(),
                Value<String> ingredientsJson = const Value.absent(),
                Value<String> stepsJson = const Value.absent(),
                Value<String> prepTasksJson = const Value.absent(),
                Value<String> freezerJson = const Value.absent(),
                Value<String> safetyJson = const Value.absent(),
                Value<String?> splitNote = const Value.absent(),
                Value<String?> carbSide = const Value.absent(),
                Value<double?> kcalPerPortion = const Value.absent(),
                Value<double?> proteinPerPortion = const Value.absent(),
                Value<double?> carbsPerPortion = const Value.absent(),
                Value<double?> fiberPerPortion = const Value.absent(),
                Value<String?> costNote = const Value.absent(),
                Value<String?> photoUrl = const Value.absent(),
                Value<String> tagsJson = const Value.absent(),
                Value<String?> tweakNotes = const Value.absent(),
                Value<String?> serviceJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DishesCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                nameAr: nameAr,
                mealType: mealType,
                proteinType: proteinType,
                tradition: tradition,
                heat: heat,
                difficulty: difficulty,
                activeMin: activeMin,
                totalMin: totalMin,
                status: status,
                source: source,
                sourceUrl: sourceUrl,
                equipment: equipment,
                summary: summary,
                componentsJson: componentsJson,
                ingredientsJson: ingredientsJson,
                stepsJson: stepsJson,
                prepTasksJson: prepTasksJson,
                freezerJson: freezerJson,
                safetyJson: safetyJson,
                splitNote: splitNote,
                carbSide: carbSide,
                kcalPerPortion: kcalPerPortion,
                proteinPerPortion: proteinPerPortion,
                carbsPerPortion: carbsPerPortion,
                fiberPerPortion: fiberPerPortion,
                costNote: costNote,
                photoUrl: photoUrl,
                tagsJson: tagsJson,
                tweakNotes: tweakNotes,
                serviceJson: serviceJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DishesTable, Dish>(table),
                  BaseReferences<_$AppDatabase, $DishesTable, Dish>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DishesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DishesTable,
      Dish,
      $$DishesTableFilterComposer,
      $$DishesTableOrderingComposer,
      $$DishesTableAnnotationComposer,
      $$DishesTableCreateCompanionBuilder,
      $$DishesTableUpdateCompanionBuilder,
      (Dish, BaseReferences<_$AppDatabase, $DishesTable, Dish>),
      Dish,
      PrefetchHooks Function()
    >;
typedef $$PlanEntriesTableCreateCompanionBuilder =
    PlanEntriesCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required DateTime day,
      required String slot,
      Value<String?> dishId,
      Value<String?> freeText,
      Value<bool> carbDay,
      Value<String> status,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$PlanEntriesTableUpdateCompanionBuilder =
    PlanEntriesCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<DateTime> day,
      Value<String> slot,
      Value<String?> dishId,
      Value<String?> freeText,
      Value<bool> carbDay,
      Value<String> status,
      Value<String?> note,
      Value<int> rowid,
    });

class $$PlanEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $PlanEntriesTable> {
  $$PlanEntriesTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get slot => $composableBuilder(
    column: $table.slot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dishId => $composableBuilder(
    column: $table.dishId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get freeText => $composableBuilder(
    column: $table.freeText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get carbDay => $composableBuilder(
    column: $table.carbDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlanEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $PlanEntriesTable> {
  $$PlanEntriesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get slot => $composableBuilder(
    column: $table.slot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dishId => $composableBuilder(
    column: $table.dishId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get freeText => $composableBuilder(
    column: $table.freeText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get carbDay => $composableBuilder(
    column: $table.carbDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlanEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlanEntriesTable> {
  $$PlanEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get slot =>
      $composableBuilder(column: $table.slot, builder: (column) => column);

  GeneratedColumn<String> get dishId =>
      $composableBuilder(column: $table.dishId, builder: (column) => column);

  GeneratedColumn<String> get freeText =>
      $composableBuilder(column: $table.freeText, builder: (column) => column);

  GeneratedColumn<bool> get carbDay =>
      $composableBuilder(column: $table.carbDay, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$PlanEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlanEntriesTable,
          PlanEntry,
          $$PlanEntriesTableFilterComposer,
          $$PlanEntriesTableOrderingComposer,
          $$PlanEntriesTableAnnotationComposer,
          $$PlanEntriesTableCreateCompanionBuilder,
          $$PlanEntriesTableUpdateCompanionBuilder,
          (
            PlanEntry,
            BaseReferences<_$AppDatabase, $PlanEntriesTable, PlanEntry>,
          ),
          PlanEntry,
          PrefetchHooks Function()
        > {
  $$PlanEntriesTableTableManager(_$AppDatabase db, $PlanEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlanEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlanEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlanEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<String> slot = const Value.absent(),
                Value<String?> dishId = const Value.absent(),
                Value<String?> freeText = const Value.absent(),
                Value<bool> carbDay = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlanEntriesCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                day: day,
                slot: slot,
                dishId: dishId,
                freeText: freeText,
                carbDay: carbDay,
                status: status,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required DateTime day,
                required String slot,
                Value<String?> dishId = const Value.absent(),
                Value<String?> freeText = const Value.absent(),
                Value<bool> carbDay = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlanEntriesCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                day: day,
                slot: slot,
                dishId: dishId,
                freeText: freeText,
                carbDay: carbDay,
                status: status,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlanEntriesTable, PlanEntry>(table),
                  BaseReferences<_$AppDatabase, $PlanEntriesTable, PlanEntry>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlanEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlanEntriesTable,
      PlanEntry,
      $$PlanEntriesTableFilterComposer,
      $$PlanEntriesTableOrderingComposer,
      $$PlanEntriesTableAnnotationComposer,
      $$PlanEntriesTableCreateCompanionBuilder,
      $$PlanEntriesTableUpdateCompanionBuilder,
      (PlanEntry, BaseReferences<_$AppDatabase, $PlanEntriesTable, PlanEntry>),
      PlanEntry,
      PrefetchHooks Function()
    >;
typedef $$ShoppingItemsTableCreateCompanionBuilder =
    ShoppingItemsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required DateTime weekStart,
      Value<String?> ingredientId,
      required String name,
      Value<double?> qty,
      Value<String?> unit,
      required String shop,
      Value<bool> checked,
      Value<bool> manual,
      Value<double?> priceEgp,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$ShoppingItemsTableUpdateCompanionBuilder =
    ShoppingItemsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<DateTime> weekStart,
      Value<String?> ingredientId,
      Value<String> name,
      Value<double?> qty,
      Value<String?> unit,
      Value<String> shop,
      Value<bool> checked,
      Value<bool> manual,
      Value<double?> priceEgp,
      Value<String?> note,
      Value<int> rowid,
    });

class $$ShoppingItemsTableFilterComposer
    extends Composer<_$AppDatabase, $ShoppingItemsTable> {
  $$ShoppingItemsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ingredientId => $composableBuilder(
    column: $table.ingredientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shop => $composableBuilder(
    column: $table.shop,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get checked => $composableBuilder(
    column: $table.checked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get manual => $composableBuilder(
    column: $table.manual,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get priceEgp => $composableBuilder(
    column: $table.priceEgp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShoppingItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $ShoppingItemsTable> {
  $$ShoppingItemsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ingredientId => $composableBuilder(
    column: $table.ingredientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shop => $composableBuilder(
    column: $table.shop,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get checked => $composableBuilder(
    column: $table.checked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get manual => $composableBuilder(
    column: $table.manual,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get priceEgp => $composableBuilder(
    column: $table.priceEgp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShoppingItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShoppingItemsTable> {
  $$ShoppingItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<DateTime> get weekStart =>
      $composableBuilder(column: $table.weekStart, builder: (column) => column);

  GeneratedColumn<String> get ingredientId => $composableBuilder(
    column: $table.ingredientId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get qty =>
      $composableBuilder(column: $table.qty, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get shop =>
      $composableBuilder(column: $table.shop, builder: (column) => column);

  GeneratedColumn<bool> get checked =>
      $composableBuilder(column: $table.checked, builder: (column) => column);

  GeneratedColumn<bool> get manual =>
      $composableBuilder(column: $table.manual, builder: (column) => column);

  GeneratedColumn<double> get priceEgp =>
      $composableBuilder(column: $table.priceEgp, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$ShoppingItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ShoppingItemsTable,
          ShoppingItem,
          $$ShoppingItemsTableFilterComposer,
          $$ShoppingItemsTableOrderingComposer,
          $$ShoppingItemsTableAnnotationComposer,
          $$ShoppingItemsTableCreateCompanionBuilder,
          $$ShoppingItemsTableUpdateCompanionBuilder,
          (
            ShoppingItem,
            BaseReferences<_$AppDatabase, $ShoppingItemsTable, ShoppingItem>,
          ),
          ShoppingItem,
          PrefetchHooks Function()
        > {
  $$ShoppingItemsTableTableManager(_$AppDatabase db, $ShoppingItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShoppingItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShoppingItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShoppingItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<DateTime> weekStart = const Value.absent(),
                Value<String?> ingredientId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double?> qty = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<String> shop = const Value.absent(),
                Value<bool> checked = const Value.absent(),
                Value<bool> manual = const Value.absent(),
                Value<double?> priceEgp = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShoppingItemsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                weekStart: weekStart,
                ingredientId: ingredientId,
                name: name,
                qty: qty,
                unit: unit,
                shop: shop,
                checked: checked,
                manual: manual,
                priceEgp: priceEgp,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required DateTime weekStart,
                Value<String?> ingredientId = const Value.absent(),
                required String name,
                Value<double?> qty = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                required String shop,
                Value<bool> checked = const Value.absent(),
                Value<bool> manual = const Value.absent(),
                Value<double?> priceEgp = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ShoppingItemsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                weekStart: weekStart,
                ingredientId: ingredientId,
                name: name,
                qty: qty,
                unit: unit,
                shop: shop,
                checked: checked,
                manual: manual,
                priceEgp: priceEgp,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShoppingItemsTable, ShoppingItem>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ShoppingItemsTable,
                    ShoppingItem
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ShoppingItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ShoppingItemsTable,
      ShoppingItem,
      $$ShoppingItemsTableFilterComposer,
      $$ShoppingItemsTableOrderingComposer,
      $$ShoppingItemsTableAnnotationComposer,
      $$ShoppingItemsTableCreateCompanionBuilder,
      $$ShoppingItemsTableUpdateCompanionBuilder,
      (
        ShoppingItem,
        BaseReferences<_$AppDatabase, $ShoppingItemsTable, ShoppingItem>,
      ),
      ShoppingItem,
      PrefetchHooks Function()
    >;
typedef $$PantryStocksTableCreateCompanionBuilder =
    PantryStocksCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String?> ingredientId,
      required String name,
      required String location,
      Value<double?> qty,
      Value<String?> unit,
      Value<DateTime?> useBy,
      Value<int> rowid,
    });
typedef $$PantryStocksTableUpdateCompanionBuilder =
    PantryStocksCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String?> ingredientId,
      Value<String> name,
      Value<String> location,
      Value<double?> qty,
      Value<String?> unit,
      Value<DateTime?> useBy,
      Value<int> rowid,
    });

class $$PantryStocksTableFilterComposer
    extends Composer<_$AppDatabase, $PantryStocksTable> {
  $$PantryStocksTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ingredientId => $composableBuilder(
    column: $table.ingredientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get useBy => $composableBuilder(
    column: $table.useBy,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PantryStocksTableOrderingComposer
    extends Composer<_$AppDatabase, $PantryStocksTable> {
  $$PantryStocksTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ingredientId => $composableBuilder(
    column: $table.ingredientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get useBy => $composableBuilder(
    column: $table.useBy,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PantryStocksTableAnnotationComposer
    extends Composer<_$AppDatabase, $PantryStocksTable> {
  $$PantryStocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get ingredientId => $composableBuilder(
    column: $table.ingredientId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<double> get qty =>
      $composableBuilder(column: $table.qty, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<DateTime> get useBy =>
      $composableBuilder(column: $table.useBy, builder: (column) => column);
}

class $$PantryStocksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PantryStocksTable,
          PantryStock,
          $$PantryStocksTableFilterComposer,
          $$PantryStocksTableOrderingComposer,
          $$PantryStocksTableAnnotationComposer,
          $$PantryStocksTableCreateCompanionBuilder,
          $$PantryStocksTableUpdateCompanionBuilder,
          (
            PantryStock,
            BaseReferences<_$AppDatabase, $PantryStocksTable, PantryStock>,
          ),
          PantryStock,
          PrefetchHooks Function()
        > {
  $$PantryStocksTableTableManager(_$AppDatabase db, $PantryStocksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PantryStocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PantryStocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PantryStocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String?> ingredientId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<double?> qty = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<DateTime?> useBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PantryStocksCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                ingredientId: ingredientId,
                name: name,
                location: location,
                qty: qty,
                unit: unit,
                useBy: useBy,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String?> ingredientId = const Value.absent(),
                required String name,
                required String location,
                Value<double?> qty = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<DateTime?> useBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PantryStocksCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                ingredientId: ingredientId,
                name: name,
                location: location,
                qty: qty,
                unit: unit,
                useBy: useBy,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PantryStocksTable, PantryStock>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PantryStocksTable,
                    PantryStock
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PantryStocksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PantryStocksTable,
      PantryStock,
      $$PantryStocksTableFilterComposer,
      $$PantryStocksTableOrderingComposer,
      $$PantryStocksTableAnnotationComposer,
      $$PantryStocksTableCreateCompanionBuilder,
      $$PantryStocksTableUpdateCompanionBuilder,
      (
        PantryStock,
        BaseReferences<_$AppDatabase, $PantryStocksTable, PantryStock>,
      ),
      PantryStock,
      PrefetchHooks Function()
    >;
typedef $$FreezerBagsTableCreateCompanionBuilder =
    FreezerBagsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String?> dishId,
      required String label,
      Value<String?> protein,
      Value<String?> treatment,
      Value<String?> split,
      Value<DateTime?> cookDay,
      required DateTime packedOn,
      Value<DateTime?> useBy,
      Value<String> location,
      Value<String> status,
      Value<String?> atThaw,
      Value<bool> emergencyBuffer,
      Value<int> rowid,
    });
typedef $$FreezerBagsTableUpdateCompanionBuilder =
    FreezerBagsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String?> dishId,
      Value<String> label,
      Value<String?> protein,
      Value<String?> treatment,
      Value<String?> split,
      Value<DateTime?> cookDay,
      Value<DateTime> packedOn,
      Value<DateTime?> useBy,
      Value<String> location,
      Value<String> status,
      Value<String?> atThaw,
      Value<bool> emergencyBuffer,
      Value<int> rowid,
    });

class $$FreezerBagsTableFilterComposer
    extends Composer<_$AppDatabase, $FreezerBagsTable> {
  $$FreezerBagsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dishId => $composableBuilder(
    column: $table.dishId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get protein => $composableBuilder(
    column: $table.protein,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get treatment => $composableBuilder(
    column: $table.treatment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get split => $composableBuilder(
    column: $table.split,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get cookDay => $composableBuilder(
    column: $table.cookDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get packedOn => $composableBuilder(
    column: $table.packedOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get useBy => $composableBuilder(
    column: $table.useBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get atThaw => $composableBuilder(
    column: $table.atThaw,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get emergencyBuffer => $composableBuilder(
    column: $table.emergencyBuffer,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FreezerBagsTableOrderingComposer
    extends Composer<_$AppDatabase, $FreezerBagsTable> {
  $$FreezerBagsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dishId => $composableBuilder(
    column: $table.dishId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get protein => $composableBuilder(
    column: $table.protein,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get treatment => $composableBuilder(
    column: $table.treatment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get split => $composableBuilder(
    column: $table.split,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cookDay => $composableBuilder(
    column: $table.cookDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get packedOn => $composableBuilder(
    column: $table.packedOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get useBy => $composableBuilder(
    column: $table.useBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get atThaw => $composableBuilder(
    column: $table.atThaw,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get emergencyBuffer => $composableBuilder(
    column: $table.emergencyBuffer,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FreezerBagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FreezerBagsTable> {
  $$FreezerBagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get dishId =>
      $composableBuilder(column: $table.dishId, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<String> get protein =>
      $composableBuilder(column: $table.protein, builder: (column) => column);

  GeneratedColumn<String> get treatment =>
      $composableBuilder(column: $table.treatment, builder: (column) => column);

  GeneratedColumn<String> get split =>
      $composableBuilder(column: $table.split, builder: (column) => column);

  GeneratedColumn<DateTime> get cookDay =>
      $composableBuilder(column: $table.cookDay, builder: (column) => column);

  GeneratedColumn<DateTime> get packedOn =>
      $composableBuilder(column: $table.packedOn, builder: (column) => column);

  GeneratedColumn<DateTime> get useBy =>
      $composableBuilder(column: $table.useBy, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get atThaw =>
      $composableBuilder(column: $table.atThaw, builder: (column) => column);

  GeneratedColumn<bool> get emergencyBuffer => $composableBuilder(
    column: $table.emergencyBuffer,
    builder: (column) => column,
  );
}

class $$FreezerBagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FreezerBagsTable,
          FreezerBag,
          $$FreezerBagsTableFilterComposer,
          $$FreezerBagsTableOrderingComposer,
          $$FreezerBagsTableAnnotationComposer,
          $$FreezerBagsTableCreateCompanionBuilder,
          $$FreezerBagsTableUpdateCompanionBuilder,
          (
            FreezerBag,
            BaseReferences<_$AppDatabase, $FreezerBagsTable, FreezerBag>,
          ),
          FreezerBag,
          PrefetchHooks Function()
        > {
  $$FreezerBagsTableTableManager(_$AppDatabase db, $FreezerBagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FreezerBagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FreezerBagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FreezerBagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String?> dishId = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<String?> protein = const Value.absent(),
                Value<String?> treatment = const Value.absent(),
                Value<String?> split = const Value.absent(),
                Value<DateTime?> cookDay = const Value.absent(),
                Value<DateTime> packedOn = const Value.absent(),
                Value<DateTime?> useBy = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> atThaw = const Value.absent(),
                Value<bool> emergencyBuffer = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FreezerBagsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                dishId: dishId,
                label: label,
                protein: protein,
                treatment: treatment,
                split: split,
                cookDay: cookDay,
                packedOn: packedOn,
                useBy: useBy,
                location: location,
                status: status,
                atThaw: atThaw,
                emergencyBuffer: emergencyBuffer,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String?> dishId = const Value.absent(),
                required String label,
                Value<String?> protein = const Value.absent(),
                Value<String?> treatment = const Value.absent(),
                Value<String?> split = const Value.absent(),
                Value<DateTime?> cookDay = const Value.absent(),
                required DateTime packedOn,
                Value<DateTime?> useBy = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> atThaw = const Value.absent(),
                Value<bool> emergencyBuffer = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FreezerBagsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                dishId: dishId,
                label: label,
                protein: protein,
                treatment: treatment,
                split: split,
                cookDay: cookDay,
                packedOn: packedOn,
                useBy: useBy,
                location: location,
                status: status,
                atThaw: atThaw,
                emergencyBuffer: emergencyBuffer,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FreezerBagsTable, FreezerBag>(table),
                  BaseReferences<_$AppDatabase, $FreezerBagsTable, FreezerBag>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FreezerBagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FreezerBagsTable,
      FreezerBag,
      $$FreezerBagsTableFilterComposer,
      $$FreezerBagsTableOrderingComposer,
      $$FreezerBagsTableAnnotationComposer,
      $$FreezerBagsTableCreateCompanionBuilder,
      $$FreezerBagsTableUpdateCompanionBuilder,
      (
        FreezerBag,
        BaseReferences<_$AppDatabase, $FreezerBagsTable, FreezerBag>,
      ),
      FreezerBag,
      PrefetchHooks Function()
    >;
typedef $$PrepSessionsTableCreateCompanionBuilder =
    PrepSessionsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required DateTime day,
      required String kind,
      Value<String> timelineJson,
      Value<String> doneJson,
      Value<DateTime?> startAt,
      Value<int> rowid,
    });
typedef $$PrepSessionsTableUpdateCompanionBuilder =
    PrepSessionsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<DateTime> day,
      Value<String> kind,
      Value<String> timelineJson,
      Value<String> doneJson,
      Value<DateTime?> startAt,
      Value<int> rowid,
    });

class $$PrepSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $PrepSessionsTable> {
  $$PrepSessionsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timelineJson => $composableBuilder(
    column: $table.timelineJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get doneJson => $composableBuilder(
    column: $table.doneJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PrepSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $PrepSessionsTable> {
  $$PrepSessionsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timelineJson => $composableBuilder(
    column: $table.timelineJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get doneJson => $composableBuilder(
    column: $table.doneJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PrepSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PrepSessionsTable> {
  $$PrepSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get timelineJson => $composableBuilder(
    column: $table.timelineJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get doneJson =>
      $composableBuilder(column: $table.doneJson, builder: (column) => column);

  GeneratedColumn<DateTime> get startAt =>
      $composableBuilder(column: $table.startAt, builder: (column) => column);
}

class $$PrepSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PrepSessionsTable,
          PrepSession,
          $$PrepSessionsTableFilterComposer,
          $$PrepSessionsTableOrderingComposer,
          $$PrepSessionsTableAnnotationComposer,
          $$PrepSessionsTableCreateCompanionBuilder,
          $$PrepSessionsTableUpdateCompanionBuilder,
          (
            PrepSession,
            BaseReferences<_$AppDatabase, $PrepSessionsTable, PrepSession>,
          ),
          PrepSession,
          PrefetchHooks Function()
        > {
  $$PrepSessionsTableTableManager(_$AppDatabase db, $PrepSessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PrepSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PrepSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PrepSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> timelineJson = const Value.absent(),
                Value<String> doneJson = const Value.absent(),
                Value<DateTime?> startAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PrepSessionsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                day: day,
                kind: kind,
                timelineJson: timelineJson,
                doneJson: doneJson,
                startAt: startAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required DateTime day,
                required String kind,
                Value<String> timelineJson = const Value.absent(),
                Value<String> doneJson = const Value.absent(),
                Value<DateTime?> startAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PrepSessionsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                day: day,
                kind: kind,
                timelineJson: timelineJson,
                doneJson: doneJson,
                startAt: startAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PrepSessionsTable, PrepSession>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PrepSessionsTable,
                    PrepSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PrepSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PrepSessionsTable,
      PrepSession,
      $$PrepSessionsTableFilterComposer,
      $$PrepSessionsTableOrderingComposer,
      $$PrepSessionsTableAnnotationComposer,
      $$PrepSessionsTableCreateCompanionBuilder,
      $$PrepSessionsTableUpdateCompanionBuilder,
      (
        PrepSession,
        BaseReferences<_$AppDatabase, $PrepSessionsTable, PrepSession>,
      ),
      PrepSession,
      PrefetchHooks Function()
    >;
typedef $$PrepBatchesTableCreateCompanionBuilder =
    PrepBatchesCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String componentId,
      required String name,
      required DateTime madeOn,
      required DateTime useBy,
      required double qty,
      required double qtyLeft,
      Value<String> unit,
      Value<String> location,
      Value<String?> sessionId,
      Value<String> status,
      Value<int> rowid,
    });
typedef $$PrepBatchesTableUpdateCompanionBuilder =
    PrepBatchesCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> componentId,
      Value<String> name,
      Value<DateTime> madeOn,
      Value<DateTime> useBy,
      Value<double> qty,
      Value<double> qtyLeft,
      Value<String> unit,
      Value<String> location,
      Value<String?> sessionId,
      Value<String> status,
      Value<int> rowid,
    });

class $$PrepBatchesTableFilterComposer
    extends Composer<_$AppDatabase, $PrepBatchesTable> {
  $$PrepBatchesTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get componentId => $composableBuilder(
    column: $table.componentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get madeOn => $composableBuilder(
    column: $table.madeOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get useBy => $composableBuilder(
    column: $table.useBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qtyLeft => $composableBuilder(
    column: $table.qtyLeft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PrepBatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $PrepBatchesTable> {
  $$PrepBatchesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get componentId => $composableBuilder(
    column: $table.componentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get madeOn => $composableBuilder(
    column: $table.madeOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get useBy => $composableBuilder(
    column: $table.useBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qtyLeft => $composableBuilder(
    column: $table.qtyLeft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PrepBatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PrepBatchesTable> {
  $$PrepBatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get componentId => $composableBuilder(
    column: $table.componentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get madeOn =>
      $composableBuilder(column: $table.madeOn, builder: (column) => column);

  GeneratedColumn<DateTime> get useBy =>
      $composableBuilder(column: $table.useBy, builder: (column) => column);

  GeneratedColumn<double> get qty =>
      $composableBuilder(column: $table.qty, builder: (column) => column);

  GeneratedColumn<double> get qtyLeft =>
      $composableBuilder(column: $table.qtyLeft, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);
}

class $$PrepBatchesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PrepBatchesTable,
          PrepBatch,
          $$PrepBatchesTableFilterComposer,
          $$PrepBatchesTableOrderingComposer,
          $$PrepBatchesTableAnnotationComposer,
          $$PrepBatchesTableCreateCompanionBuilder,
          $$PrepBatchesTableUpdateCompanionBuilder,
          (
            PrepBatch,
            BaseReferences<_$AppDatabase, $PrepBatchesTable, PrepBatch>,
          ),
          PrepBatch,
          PrefetchHooks Function()
        > {
  $$PrepBatchesTableTableManager(_$AppDatabase db, $PrepBatchesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PrepBatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PrepBatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PrepBatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> componentId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> madeOn = const Value.absent(),
                Value<DateTime> useBy = const Value.absent(),
                Value<double> qty = const Value.absent(),
                Value<double> qtyLeft = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<String?> sessionId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PrepBatchesCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                componentId: componentId,
                name: name,
                madeOn: madeOn,
                useBy: useBy,
                qty: qty,
                qtyLeft: qtyLeft,
                unit: unit,
                location: location,
                sessionId: sessionId,
                status: status,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String componentId,
                required String name,
                required DateTime madeOn,
                required DateTime useBy,
                required double qty,
                required double qtyLeft,
                Value<String> unit = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<String?> sessionId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PrepBatchesCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                componentId: componentId,
                name: name,
                madeOn: madeOn,
                useBy: useBy,
                qty: qty,
                qtyLeft: qtyLeft,
                unit: unit,
                location: location,
                sessionId: sessionId,
                status: status,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PrepBatchesTable, PrepBatch>(table),
                  BaseReferences<_$AppDatabase, $PrepBatchesTable, PrepBatch>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PrepBatchesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PrepBatchesTable,
      PrepBatch,
      $$PrepBatchesTableFilterComposer,
      $$PrepBatchesTableOrderingComposer,
      $$PrepBatchesTableAnnotationComposer,
      $$PrepBatchesTableCreateCompanionBuilder,
      $$PrepBatchesTableUpdateCompanionBuilder,
      (PrepBatch, BaseReferences<_$AppDatabase, $PrepBatchesTable, PrepBatch>),
      PrepBatch,
      PrefetchHooks Function()
    >;
typedef $$RatingsTableCreateCompanionBuilder =
    RatingsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String dishId,
      required String person,
      required DateTime day,
      required String verdict,
      Value<int?> stars,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$RatingsTableUpdateCompanionBuilder =
    RatingsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> dishId,
      Value<String> person,
      Value<DateTime> day,
      Value<String> verdict,
      Value<int?> stars,
      Value<String?> note,
      Value<int> rowid,
    });

class $$RatingsTableFilterComposer
    extends Composer<_$AppDatabase, $RatingsTable> {
  $$RatingsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dishId => $composableBuilder(
    column: $table.dishId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get verdict => $composableBuilder(
    column: $table.verdict,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get stars => $composableBuilder(
    column: $table.stars,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RatingsTableOrderingComposer
    extends Composer<_$AppDatabase, $RatingsTable> {
  $$RatingsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dishId => $composableBuilder(
    column: $table.dishId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get verdict => $composableBuilder(
    column: $table.verdict,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get stars => $composableBuilder(
    column: $table.stars,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RatingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RatingsTable> {
  $$RatingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get dishId =>
      $composableBuilder(column: $table.dishId, builder: (column) => column);

  GeneratedColumn<String> get person =>
      $composableBuilder(column: $table.person, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get verdict =>
      $composableBuilder(column: $table.verdict, builder: (column) => column);

  GeneratedColumn<int> get stars =>
      $composableBuilder(column: $table.stars, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$RatingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RatingsTable,
          Rating,
          $$RatingsTableFilterComposer,
          $$RatingsTableOrderingComposer,
          $$RatingsTableAnnotationComposer,
          $$RatingsTableCreateCompanionBuilder,
          $$RatingsTableUpdateCompanionBuilder,
          (Rating, BaseReferences<_$AppDatabase, $RatingsTable, Rating>),
          Rating,
          PrefetchHooks Function()
        > {
  $$RatingsTableTableManager(_$AppDatabase db, $RatingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RatingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RatingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RatingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> dishId = const Value.absent(),
                Value<String> person = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<String> verdict = const Value.absent(),
                Value<int?> stars = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RatingsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                dishId: dishId,
                person: person,
                day: day,
                verdict: verdict,
                stars: stars,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String dishId,
                required String person,
                required DateTime day,
                required String verdict,
                Value<int?> stars = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RatingsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                dishId: dishId,
                person: person,
                day: day,
                verdict: verdict,
                stars: stars,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RatingsTable, Rating>(table),
                  BaseReferences<_$AppDatabase, $RatingsTable, Rating>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RatingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RatingsTable,
      Rating,
      $$RatingsTableFilterComposer,
      $$RatingsTableOrderingComposer,
      $$RatingsTableAnnotationComposer,
      $$RatingsTableCreateCompanionBuilder,
      $$RatingsTableUpdateCompanionBuilder,
      (Rating, BaseReferences<_$AppDatabase, $RatingsTable, Rating>),
      Rating,
      PrefetchHooks Function()
    >;
typedef $$WeighInsTableCreateCompanionBuilder =
    WeighInsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String person,
      required DateTime day,
      required double kg,
      Value<double?> waistCm,
      Value<String> source,
      Value<int> rowid,
    });
typedef $$WeighInsTableUpdateCompanionBuilder =
    WeighInsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> person,
      Value<DateTime> day,
      Value<double> kg,
      Value<double?> waistCm,
      Value<String> source,
      Value<int> rowid,
    });

class $$WeighInsTableFilterComposer
    extends Composer<_$AppDatabase, $WeighInsTable> {
  $$WeighInsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get kg => $composableBuilder(
    column: $table.kg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get waistCm => $composableBuilder(
    column: $table.waistCm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WeighInsTableOrderingComposer
    extends Composer<_$AppDatabase, $WeighInsTable> {
  $$WeighInsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get kg => $composableBuilder(
    column: $table.kg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get waistCm => $composableBuilder(
    column: $table.waistCm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WeighInsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WeighInsTable> {
  $$WeighInsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get person =>
      $composableBuilder(column: $table.person, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<double> get kg =>
      $composableBuilder(column: $table.kg, builder: (column) => column);

  GeneratedColumn<double> get waistCm =>
      $composableBuilder(column: $table.waistCm, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);
}

class $$WeighInsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WeighInsTable,
          WeighIn,
          $$WeighInsTableFilterComposer,
          $$WeighInsTableOrderingComposer,
          $$WeighInsTableAnnotationComposer,
          $$WeighInsTableCreateCompanionBuilder,
          $$WeighInsTableUpdateCompanionBuilder,
          (WeighIn, BaseReferences<_$AppDatabase, $WeighInsTable, WeighIn>),
          WeighIn,
          PrefetchHooks Function()
        > {
  $$WeighInsTableTableManager(_$AppDatabase db, $WeighInsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WeighInsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WeighInsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WeighInsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> person = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<double> kg = const Value.absent(),
                Value<double?> waistCm = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeighInsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                person: person,
                day: day,
                kg: kg,
                waistCm: waistCm,
                source: source,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String person,
                required DateTime day,
                required double kg,
                Value<double?> waistCm = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeighInsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                person: person,
                day: day,
                kg: kg,
                waistCm: waistCm,
                source: source,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WeighInsTable, WeighIn>(table),
                  BaseReferences<_$AppDatabase, $WeighInsTable, WeighIn>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WeighInsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WeighInsTable,
      WeighIn,
      $$WeighInsTableFilterComposer,
      $$WeighInsTableOrderingComposer,
      $$WeighInsTableAnnotationComposer,
      $$WeighInsTableCreateCompanionBuilder,
      $$WeighInsTableUpdateCompanionBuilder,
      (WeighIn, BaseReferences<_$AppDatabase, $WeighInsTable, WeighIn>),
      WeighIn,
      PrefetchHooks Function()
    >;
typedef $$DailyMetricsTableCreateCompanionBuilder =
    DailyMetricsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String person,
      required DateTime day,
      Value<int?> steps,
      Value<double?> sleepHours,
      Value<int?> systolic,
      Value<int?> diastolic,
      Value<double?> fastingGlucose,
      Value<double?> waterL,
      Value<String> source,
      Value<int> rowid,
    });
typedef $$DailyMetricsTableUpdateCompanionBuilder =
    DailyMetricsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> person,
      Value<DateTime> day,
      Value<int?> steps,
      Value<double?> sleepHours,
      Value<int?> systolic,
      Value<int?> diastolic,
      Value<double?> fastingGlucose,
      Value<double?> waterL,
      Value<String> source,
      Value<int> rowid,
    });

class $$DailyMetricsTableFilterComposer
    extends Composer<_$AppDatabase, $DailyMetricsTable> {
  $$DailyMetricsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get steps => $composableBuilder(
    column: $table.steps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sleepHours => $composableBuilder(
    column: $table.sleepHours,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get systolic => $composableBuilder(
    column: $table.systolic,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get diastolic => $composableBuilder(
    column: $table.diastolic,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fastingGlucose => $composableBuilder(
    column: $table.fastingGlucose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get waterL => $composableBuilder(
    column: $table.waterL,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DailyMetricsTableOrderingComposer
    extends Composer<_$AppDatabase, $DailyMetricsTable> {
  $$DailyMetricsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get steps => $composableBuilder(
    column: $table.steps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sleepHours => $composableBuilder(
    column: $table.sleepHours,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get systolic => $composableBuilder(
    column: $table.systolic,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get diastolic => $composableBuilder(
    column: $table.diastolic,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fastingGlucose => $composableBuilder(
    column: $table.fastingGlucose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get waterL => $composableBuilder(
    column: $table.waterL,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DailyMetricsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DailyMetricsTable> {
  $$DailyMetricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get person =>
      $composableBuilder(column: $table.person, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get steps =>
      $composableBuilder(column: $table.steps, builder: (column) => column);

  GeneratedColumn<double> get sleepHours => $composableBuilder(
    column: $table.sleepHours,
    builder: (column) => column,
  );

  GeneratedColumn<int> get systolic =>
      $composableBuilder(column: $table.systolic, builder: (column) => column);

  GeneratedColumn<int> get diastolic =>
      $composableBuilder(column: $table.diastolic, builder: (column) => column);

  GeneratedColumn<double> get fastingGlucose => $composableBuilder(
    column: $table.fastingGlucose,
    builder: (column) => column,
  );

  GeneratedColumn<double> get waterL =>
      $composableBuilder(column: $table.waterL, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);
}

class $$DailyMetricsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DailyMetricsTable,
          DailyMetric,
          $$DailyMetricsTableFilterComposer,
          $$DailyMetricsTableOrderingComposer,
          $$DailyMetricsTableAnnotationComposer,
          $$DailyMetricsTableCreateCompanionBuilder,
          $$DailyMetricsTableUpdateCompanionBuilder,
          (
            DailyMetric,
            BaseReferences<_$AppDatabase, $DailyMetricsTable, DailyMetric>,
          ),
          DailyMetric,
          PrefetchHooks Function()
        > {
  $$DailyMetricsTableTableManager(_$AppDatabase db, $DailyMetricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyMetricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DailyMetricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DailyMetricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> person = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<int?> steps = const Value.absent(),
                Value<double?> sleepHours = const Value.absent(),
                Value<int?> systolic = const Value.absent(),
                Value<int?> diastolic = const Value.absent(),
                Value<double?> fastingGlucose = const Value.absent(),
                Value<double?> waterL = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyMetricsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                person: person,
                day: day,
                steps: steps,
                sleepHours: sleepHours,
                systolic: systolic,
                diastolic: diastolic,
                fastingGlucose: fastingGlucose,
                waterL: waterL,
                source: source,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String person,
                required DateTime day,
                Value<int?> steps = const Value.absent(),
                Value<double?> sleepHours = const Value.absent(),
                Value<int?> systolic = const Value.absent(),
                Value<int?> diastolic = const Value.absent(),
                Value<double?> fastingGlucose = const Value.absent(),
                Value<double?> waterL = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyMetricsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                person: person,
                day: day,
                steps: steps,
                sleepHours: sleepHours,
                systolic: systolic,
                diastolic: diastolic,
                fastingGlucose: fastingGlucose,
                waterL: waterL,
                source: source,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DailyMetricsTable, DailyMetric>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DailyMetricsTable,
                    DailyMetric
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DailyMetricsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DailyMetricsTable,
      DailyMetric,
      $$DailyMetricsTableFilterComposer,
      $$DailyMetricsTableOrderingComposer,
      $$DailyMetricsTableAnnotationComposer,
      $$DailyMetricsTableCreateCompanionBuilder,
      $$DailyMetricsTableUpdateCompanionBuilder,
      (
        DailyMetric,
        BaseReferences<_$AppDatabase, $DailyMetricsTable, DailyMetric>,
      ),
      DailyMetric,
      PrefetchHooks Function()
    >;
typedef $$ExercisesTableCreateCompanionBuilder =
    ExercisesCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String name,
      Value<String?> nameAr,
      required String muscle,
      Value<String> equipmentJson,
      Value<bool> homeOk,
      Value<bool> gymOk,
      Value<bool> lowImpact,
      Value<String> measure,
      Value<String?> cues,
      Value<String> regressionsJson,
      Value<String> progressionsJson,
      Value<String?> imageUrl,
      Value<int> rowid,
    });
typedef $$ExercisesTableUpdateCompanionBuilder =
    ExercisesCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> name,
      Value<String?> nameAr,
      Value<String> muscle,
      Value<String> equipmentJson,
      Value<bool> homeOk,
      Value<bool> gymOk,
      Value<bool> lowImpact,
      Value<String> measure,
      Value<String?> cues,
      Value<String> regressionsJson,
      Value<String> progressionsJson,
      Value<String?> imageUrl,
      Value<int> rowid,
    });

class $$ExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get muscle => $composableBuilder(
    column: $table.muscle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipmentJson => $composableBuilder(
    column: $table.equipmentJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get homeOk => $composableBuilder(
    column: $table.homeOk,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get gymOk => $composableBuilder(
    column: $table.gymOk,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get lowImpact => $composableBuilder(
    column: $table.lowImpact,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get measure => $composableBuilder(
    column: $table.measure,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cues => $composableBuilder(
    column: $table.cues,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get regressionsJson => $composableBuilder(
    column: $table.regressionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get progressionsJson => $composableBuilder(
    column: $table.progressionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageUrl => $composableBuilder(
    column: $table.imageUrl,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get muscle => $composableBuilder(
    column: $table.muscle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipmentJson => $composableBuilder(
    column: $table.equipmentJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get homeOk => $composableBuilder(
    column: $table.homeOk,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get gymOk => $composableBuilder(
    column: $table.gymOk,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get lowImpact => $composableBuilder(
    column: $table.lowImpact,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get measure => $composableBuilder(
    column: $table.measure,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cues => $composableBuilder(
    column: $table.cues,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get regressionsJson => $composableBuilder(
    column: $table.regressionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get progressionsJson => $composableBuilder(
    column: $table.progressionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageUrl => $composableBuilder(
    column: $table.imageUrl,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nameAr =>
      $composableBuilder(column: $table.nameAr, builder: (column) => column);

  GeneratedColumn<String> get muscle =>
      $composableBuilder(column: $table.muscle, builder: (column) => column);

  GeneratedColumn<String> get equipmentJson => $composableBuilder(
    column: $table.equipmentJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get homeOk =>
      $composableBuilder(column: $table.homeOk, builder: (column) => column);

  GeneratedColumn<bool> get gymOk =>
      $composableBuilder(column: $table.gymOk, builder: (column) => column);

  GeneratedColumn<bool> get lowImpact =>
      $composableBuilder(column: $table.lowImpact, builder: (column) => column);

  GeneratedColumn<String> get measure =>
      $composableBuilder(column: $table.measure, builder: (column) => column);

  GeneratedColumn<String> get cues =>
      $composableBuilder(column: $table.cues, builder: (column) => column);

  GeneratedColumn<String> get regressionsJson => $composableBuilder(
    column: $table.regressionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get progressionsJson => $composableBuilder(
    column: $table.progressionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get imageUrl =>
      $composableBuilder(column: $table.imageUrl, builder: (column) => column);
}

class $$ExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExercisesTable,
          Exercise,
          $$ExercisesTableFilterComposer,
          $$ExercisesTableOrderingComposer,
          $$ExercisesTableAnnotationComposer,
          $$ExercisesTableCreateCompanionBuilder,
          $$ExercisesTableUpdateCompanionBuilder,
          (Exercise, BaseReferences<_$AppDatabase, $ExercisesTable, Exercise>),
          Exercise,
          PrefetchHooks Function()
        > {
  $$ExercisesTableTableManager(_$AppDatabase db, $ExercisesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> nameAr = const Value.absent(),
                Value<String> muscle = const Value.absent(),
                Value<String> equipmentJson = const Value.absent(),
                Value<bool> homeOk = const Value.absent(),
                Value<bool> gymOk = const Value.absent(),
                Value<bool> lowImpact = const Value.absent(),
                Value<String> measure = const Value.absent(),
                Value<String?> cues = const Value.absent(),
                Value<String> regressionsJson = const Value.absent(),
                Value<String> progressionsJson = const Value.absent(),
                Value<String?> imageUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExercisesCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                nameAr: nameAr,
                muscle: muscle,
                equipmentJson: equipmentJson,
                homeOk: homeOk,
                gymOk: gymOk,
                lowImpact: lowImpact,
                measure: measure,
                cues: cues,
                regressionsJson: regressionsJson,
                progressionsJson: progressionsJson,
                imageUrl: imageUrl,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String name,
                Value<String?> nameAr = const Value.absent(),
                required String muscle,
                Value<String> equipmentJson = const Value.absent(),
                Value<bool> homeOk = const Value.absent(),
                Value<bool> gymOk = const Value.absent(),
                Value<bool> lowImpact = const Value.absent(),
                Value<String> measure = const Value.absent(),
                Value<String?> cues = const Value.absent(),
                Value<String> regressionsJson = const Value.absent(),
                Value<String> progressionsJson = const Value.absent(),
                Value<String?> imageUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExercisesCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                nameAr: nameAr,
                muscle: muscle,
                equipmentJson: equipmentJson,
                homeOk: homeOk,
                gymOk: gymOk,
                lowImpact: lowImpact,
                measure: measure,
                cues: cues,
                regressionsJson: regressionsJson,
                progressionsJson: progressionsJson,
                imageUrl: imageUrl,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExercisesTable, Exercise>(table),
                  BaseReferences<_$AppDatabase, $ExercisesTable, Exercise>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExercisesTable,
      Exercise,
      $$ExercisesTableFilterComposer,
      $$ExercisesTableOrderingComposer,
      $$ExercisesTableAnnotationComposer,
      $$ExercisesTableCreateCompanionBuilder,
      $$ExercisesTableUpdateCompanionBuilder,
      (Exercise, BaseReferences<_$AppDatabase, $ExercisesTable, Exercise>),
      Exercise,
      PrefetchHooks Function()
    >;
typedef $$ProgramsTableCreateCompanionBuilder =
    ProgramsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String name,
      required String mode,
      Value<String> person,
      Value<String?> description,
      Value<String> daysJson,
      Value<bool> active,
      Value<int> rowid,
    });
typedef $$ProgramsTableUpdateCompanionBuilder =
    ProgramsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> name,
      Value<String> mode,
      Value<String> person,
      Value<String?> description,
      Value<String> daysJson,
      Value<bool> active,
      Value<int> rowid,
    });

class $$ProgramsTableFilterComposer
    extends Composer<_$AppDatabase, $ProgramsTable> {
  $$ProgramsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get daysJson => $composableBuilder(
    column: $table.daysJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgramsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgramsTable> {
  $$ProgramsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get daysJson => $composableBuilder(
    column: $table.daysJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgramsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgramsTable> {
  $$ProgramsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<String> get person =>
      $composableBuilder(column: $table.person, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get daysJson =>
      $composableBuilder(column: $table.daysJson, builder: (column) => column);

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);
}

class $$ProgramsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgramsTable,
          Program,
          $$ProgramsTableFilterComposer,
          $$ProgramsTableOrderingComposer,
          $$ProgramsTableAnnotationComposer,
          $$ProgramsTableCreateCompanionBuilder,
          $$ProgramsTableUpdateCompanionBuilder,
          (Program, BaseReferences<_$AppDatabase, $ProgramsTable, Program>),
          Program,
          PrefetchHooks Function()
        > {
  $$ProgramsTableTableManager(_$AppDatabase db, $ProgramsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgramsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgramsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgramsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<String> person = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String> daysJson = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgramsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                mode: mode,
                person: person,
                description: description,
                daysJson: daysJson,
                active: active,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String name,
                required String mode,
                Value<String> person = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String> daysJson = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgramsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                name: name,
                mode: mode,
                person: person,
                description: description,
                daysJson: daysJson,
                active: active,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProgramsTable, Program>(table),
                  BaseReferences<_$AppDatabase, $ProgramsTable, Program>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProgramsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgramsTable,
      Program,
      $$ProgramsTableFilterComposer,
      $$ProgramsTableOrderingComposer,
      $$ProgramsTableAnnotationComposer,
      $$ProgramsTableCreateCompanionBuilder,
      $$ProgramsTableUpdateCompanionBuilder,
      (Program, BaseReferences<_$AppDatabase, $ProgramsTable, Program>),
      Program,
      PrefetchHooks Function()
    >;
typedef $$WorkoutSessionsTableCreateCompanionBuilder =
    WorkoutSessionsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String person,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      required String mode,
      Value<String?> programId,
      Value<int?> dayIndex,
      Value<int?> rpe,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$WorkoutSessionsTableUpdateCompanionBuilder =
    WorkoutSessionsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> person,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<String> mode,
      Value<String?> programId,
      Value<int?> dayIndex,
      Value<int?> rpe,
      Value<String?> note,
      Value<int> rowid,
    });

class $$WorkoutSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get programId => $composableBuilder(
    column: $table.programId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dayIndex => $composableBuilder(
    column: $table.dayIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rpe => $composableBuilder(
    column: $table.rpe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkoutSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get programId => $composableBuilder(
    column: $table.programId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dayIndex => $composableBuilder(
    column: $table.dayIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rpe => $composableBuilder(
    column: $table.rpe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkoutSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutSessionsTable> {
  $$WorkoutSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get person =>
      $composableBuilder(column: $table.person, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<String> get programId =>
      $composableBuilder(column: $table.programId, builder: (column) => column);

  GeneratedColumn<int> get dayIndex =>
      $composableBuilder(column: $table.dayIndex, builder: (column) => column);

  GeneratedColumn<int> get rpe =>
      $composableBuilder(column: $table.rpe, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$WorkoutSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutSessionsTable,
          WorkoutSession,
          $$WorkoutSessionsTableFilterComposer,
          $$WorkoutSessionsTableOrderingComposer,
          $$WorkoutSessionsTableAnnotationComposer,
          $$WorkoutSessionsTableCreateCompanionBuilder,
          $$WorkoutSessionsTableUpdateCompanionBuilder,
          (
            WorkoutSession,
            BaseReferences<
              _$AppDatabase,
              $WorkoutSessionsTable,
              WorkoutSession
            >,
          ),
          WorkoutSession,
          PrefetchHooks Function()
        > {
  $$WorkoutSessionsTableTableManager(
    _$AppDatabase db,
    $WorkoutSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> person = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<String?> programId = const Value.absent(),
                Value<int?> dayIndex = const Value.absent(),
                Value<int?> rpe = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSessionsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                person: person,
                startedAt: startedAt,
                endedAt: endedAt,
                mode: mode,
                programId: programId,
                dayIndex: dayIndex,
                rpe: rpe,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String person,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                required String mode,
                Value<String?> programId = const Value.absent(),
                Value<int?> dayIndex = const Value.absent(),
                Value<int?> rpe = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSessionsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                person: person,
                startedAt: startedAt,
                endedAt: endedAt,
                mode: mode,
                programId: programId,
                dayIndex: dayIndex,
                rpe: rpe,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutSessionsTable, WorkoutSession>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $WorkoutSessionsTable,
                    WorkoutSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkoutSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutSessionsTable,
      WorkoutSession,
      $$WorkoutSessionsTableFilterComposer,
      $$WorkoutSessionsTableOrderingComposer,
      $$WorkoutSessionsTableAnnotationComposer,
      $$WorkoutSessionsTableCreateCompanionBuilder,
      $$WorkoutSessionsTableUpdateCompanionBuilder,
      (
        WorkoutSession,
        BaseReferences<_$AppDatabase, $WorkoutSessionsTable, WorkoutSession>,
      ),
      WorkoutSession,
      PrefetchHooks Function()
    >;
typedef $$WorkoutSetsTableCreateCompanionBuilder =
    WorkoutSetsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String sessionId,
      required String exerciseId,
      required int setIndex,
      Value<int?> reps,
      Value<double?> weightKg,
      Value<int?> rir,
      Value<int?> seconds,
      Value<double?> meters,
      Value<bool> completed,
      Value<int> rowid,
    });
typedef $$WorkoutSetsTableUpdateCompanionBuilder =
    WorkoutSetsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> sessionId,
      Value<String> exerciseId,
      Value<int> setIndex,
      Value<int?> reps,
      Value<double?> weightKg,
      Value<int?> rir,
      Value<int?> seconds,
      Value<double?> meters,
      Value<bool> completed,
      Value<int> rowid,
    });

class $$WorkoutSetsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get setIndex => $composableBuilder(
    column: $table.setIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rir => $composableBuilder(
    column: $table.rir,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seconds => $composableBuilder(
    column: $table.seconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get meters => $composableBuilder(
    column: $table.meters,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkoutSetsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get setIndex => $composableBuilder(
    column: $table.setIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rir => $composableBuilder(
    column: $table.rir,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seconds => $composableBuilder(
    column: $table.seconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get meters => $composableBuilder(
    column: $table.meters,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkoutSetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get setIndex =>
      $composableBuilder(column: $table.setIndex, builder: (column) => column);

  GeneratedColumn<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<int> get rir =>
      $composableBuilder(column: $table.rir, builder: (column) => column);

  GeneratedColumn<int> get seconds =>
      $composableBuilder(column: $table.seconds, builder: (column) => column);

  GeneratedColumn<double> get meters =>
      $composableBuilder(column: $table.meters, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);
}

class $$WorkoutSetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutSetsTable,
          WorkoutSet,
          $$WorkoutSetsTableFilterComposer,
          $$WorkoutSetsTableOrderingComposer,
          $$WorkoutSetsTableAnnotationComposer,
          $$WorkoutSetsTableCreateCompanionBuilder,
          $$WorkoutSetsTableUpdateCompanionBuilder,
          (
            WorkoutSet,
            BaseReferences<_$AppDatabase, $WorkoutSetsTable, WorkoutSet>,
          ),
          WorkoutSet,
          PrefetchHooks Function()
        > {
  $$WorkoutSetsTableTableManager(_$AppDatabase db, $WorkoutSetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<int> setIndex = const Value.absent(),
                Value<int?> reps = const Value.absent(),
                Value<double?> weightKg = const Value.absent(),
                Value<int?> rir = const Value.absent(),
                Value<int?> seconds = const Value.absent(),
                Value<double?> meters = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSetsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                sessionId: sessionId,
                exerciseId: exerciseId,
                setIndex: setIndex,
                reps: reps,
                weightKg: weightKg,
                rir: rir,
                seconds: seconds,
                meters: meters,
                completed: completed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String sessionId,
                required String exerciseId,
                required int setIndex,
                Value<int?> reps = const Value.absent(),
                Value<double?> weightKg = const Value.absent(),
                Value<int?> rir = const Value.absent(),
                Value<int?> seconds = const Value.absent(),
                Value<double?> meters = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSetsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                sessionId: sessionId,
                exerciseId: exerciseId,
                setIndex: setIndex,
                reps: reps,
                weightKg: weightKg,
                rir: rir,
                seconds: seconds,
                meters: meters,
                completed: completed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutSetsTable, WorkoutSet>(table),
                  BaseReferences<_$AppDatabase, $WorkoutSetsTable, WorkoutSet>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkoutSetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutSetsTable,
      WorkoutSet,
      $$WorkoutSetsTableFilterComposer,
      $$WorkoutSetsTableOrderingComposer,
      $$WorkoutSetsTableAnnotationComposer,
      $$WorkoutSetsTableCreateCompanionBuilder,
      $$WorkoutSetsTableUpdateCompanionBuilder,
      (
        WorkoutSet,
        BaseReferences<_$AppDatabase, $WorkoutSetsTable, WorkoutSet>,
      ),
      WorkoutSet,
      PrefetchHooks Function()
    >;
typedef $$ImportJobsTableCreateCompanionBuilder =
    ImportJobsCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required String kind,
      required String input,
      Value<String> status,
      Value<String?> resultJson,
      Value<String?> error,
      Value<int> rowid,
    });
typedef $$ImportJobsTableUpdateCompanionBuilder =
    ImportJobsCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<String> kind,
      Value<String> input,
      Value<String> status,
      Value<String?> resultJson,
      Value<String?> error,
      Value<int> rowid,
    });

class $$ImportJobsTableFilterComposer
    extends Composer<_$AppDatabase, $ImportJobsTable> {
  $$ImportJobsTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get input => $composableBuilder(
    column: $table.input,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resultJson => $composableBuilder(
    column: $table.resultJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ImportJobsTableOrderingComposer
    extends Composer<_$AppDatabase, $ImportJobsTable> {
  $$ImportJobsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get input => $composableBuilder(
    column: $table.input,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resultJson => $composableBuilder(
    column: $table.resultJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ImportJobsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImportJobsTable> {
  $$ImportJobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get input =>
      $composableBuilder(column: $table.input, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get resultJson => $composableBuilder(
    column: $table.resultJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);
}

class $$ImportJobsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ImportJobsTable,
          ImportJob,
          $$ImportJobsTableFilterComposer,
          $$ImportJobsTableOrderingComposer,
          $$ImportJobsTableAnnotationComposer,
          $$ImportJobsTableCreateCompanionBuilder,
          $$ImportJobsTableUpdateCompanionBuilder,
          (
            ImportJob,
            BaseReferences<_$AppDatabase, $ImportJobsTable, ImportJob>,
          ),
          ImportJob,
          PrefetchHooks Function()
        > {
  $$ImportJobsTableTableManager(_$AppDatabase db, $ImportJobsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImportJobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ImportJobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImportJobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> input = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> resultJson = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImportJobsCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                kind: kind,
                input: input,
                status: status,
                resultJson: resultJson,
                error: error,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String kind,
                required String input,
                Value<String> status = const Value.absent(),
                Value<String?> resultJson = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImportJobsCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                kind: kind,
                input: input,
                status: status,
                resultJson: resultJson,
                error: error,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ImportJobsTable, ImportJob>(table),
                  BaseReferences<_$AppDatabase, $ImportJobsTable, ImportJob>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ImportJobsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ImportJobsTable,
      ImportJob,
      $$ImportJobsTableFilterComposer,
      $$ImportJobsTableOrderingComposer,
      $$ImportJobsTableAnnotationComposer,
      $$ImportJobsTableCreateCompanionBuilder,
      $$ImportJobsTableUpdateCompanionBuilder,
      (ImportJob, BaseReferences<_$AppDatabase, $ImportJobsTable, ImportJob>),
      ImportJob,
      PrefetchHooks Function()
    >;
typedef $$CoachNotesTableCreateCompanionBuilder =
    CoachNotesCompanion Function({
      required String id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      required DateTime weekStart,
      required String kind,
      required String title,
      required String body,
      Value<String?> payloadJson,
      Value<bool> accepted,
      Value<int> rowid,
    });
typedef $$CoachNotesTableUpdateCompanionBuilder =
    CoachNotesCompanion Function({
      Value<String> id,
      Value<DateTime> updatedAt,
      Value<bool> deleted,
      Value<DateTime> weekStart,
      Value<String> kind,
      Value<String> title,
      Value<String> body,
      Value<String?> payloadJson,
      Value<bool> accepted,
      Value<int> rowid,
    });

class $$CoachNotesTableFilterComposer
    extends Composer<_$AppDatabase, $CoachNotesTable> {
  $$CoachNotesTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get accepted => $composableBuilder(
    column: $table.accepted,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CoachNotesTableOrderingComposer
    extends Composer<_$AppDatabase, $CoachNotesTable> {
  $$CoachNotesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get accepted => $composableBuilder(
    column: $table.accepted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CoachNotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CoachNotesTable> {
  $$CoachNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<DateTime> get weekStart =>
      $composableBuilder(column: $table.weekStart, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get accepted =>
      $composableBuilder(column: $table.accepted, builder: (column) => column);
}

class $$CoachNotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CoachNotesTable,
          CoachNote,
          $$CoachNotesTableFilterComposer,
          $$CoachNotesTableOrderingComposer,
          $$CoachNotesTableAnnotationComposer,
          $$CoachNotesTableCreateCompanionBuilder,
          $$CoachNotesTableUpdateCompanionBuilder,
          (
            CoachNote,
            BaseReferences<_$AppDatabase, $CoachNotesTable, CoachNote>,
          ),
          CoachNote,
          PrefetchHooks Function()
        > {
  $$CoachNotesTableTableManager(_$AppDatabase db, $CoachNotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CoachNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CoachNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CoachNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<DateTime> weekStart = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<bool> accepted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CoachNotesCompanion(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                weekStart: weekStart,
                kind: kind,
                title: title,
                body: body,
                payloadJson: payloadJson,
                accepted: accepted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required DateTime weekStart,
                required String kind,
                required String title,
                required String body,
                Value<String?> payloadJson = const Value.absent(),
                Value<bool> accepted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CoachNotesCompanion.insert(
                id: id,
                updatedAt: updatedAt,
                deleted: deleted,
                weekStart: weekStart,
                kind: kind,
                title: title,
                body: body,
                payloadJson: payloadJson,
                accepted: accepted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CoachNotesTable, CoachNote>(table),
                  BaseReferences<_$AppDatabase, $CoachNotesTable, CoachNote>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CoachNotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CoachNotesTable,
      CoachNote,
      $$CoachNotesTableFilterComposer,
      $$CoachNotesTableOrderingComposer,
      $$CoachNotesTableAnnotationComposer,
      $$CoachNotesTableCreateCompanionBuilder,
      $$CoachNotesTableUpdateCompanionBuilder,
      (CoachNote, BaseReferences<_$AppDatabase, $CoachNotesTable, CoachNote>),
      CoachNote,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder =
    SettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$SettingsTableUpdateCompanionBuilder =
    SettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          Setting,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
          Setting,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, Setting>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, Setting>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      Setting,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
      Setting,
      PrefetchHooks Function()
    >;
typedef $$OutboxTableCreateCompanionBuilder =
    OutboxCompanion Function({
      Value<int> seq,
      required String tableName_,
      required String rowId,
      required String op,
      required String payloadJson,
      Value<DateTime> createdAt,
    });
typedef $$OutboxTableUpdateCompanionBuilder =
    OutboxCompanion Function({
      Value<int> seq,
      Value<String> tableName_,
      Value<String> rowId,
      Value<String> op,
      Value<String> payloadJson,
      Value<DateTime> createdAt,
    });

class $$OutboxTableFilterComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tableName_ => $composableBuilder(
    column: $table.tableName_,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tableName_ => $composableBuilder(
    column: $table.tableName_,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get tableName_ => $composableBuilder(
    column: $table.tableName_,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rowId =>
      $composableBuilder(column: $table.rowId, builder: (column) => column);

  GeneratedColumn<String> get op =>
      $composableBuilder(column: $table.op, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OutboxTable,
          OutboxEntry,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (
            OutboxEntry,
            BaseReferences<_$AppDatabase, $OutboxTable, OutboxEntry>,
          ),
          OutboxEntry,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$AppDatabase db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                Value<String> tableName_ = const Value.absent(),
                Value<String> rowId = const Value.absent(),
                Value<String> op = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => OutboxCompanion(
                seq: seq,
                tableName_: tableName_,
                rowId: rowId,
                op: op,
                payloadJson: payloadJson,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                required String tableName_,
                required String rowId,
                required String op,
                required String payloadJson,
                Value<DateTime> createdAt = const Value.absent(),
              }) => OutboxCompanion.insert(
                seq: seq,
                tableName_: tableName_,
                rowId: rowId,
                op: op,
                payloadJson: payloadJson,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxTable, OutboxEntry>(table),
                  BaseReferences<_$AppDatabase, $OutboxTable, OutboxEntry>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OutboxTable,
      OutboxEntry,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OutboxEntry, BaseReferences<_$AppDatabase, $OutboxTable, OutboxEntry>),
      OutboxEntry,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$PeopleTableTableManager get people =>
      $$PeopleTableTableManager(_db, _db.people);
  $$IngredientsTableTableManager get ingredients =>
      $$IngredientsTableTableManager(_db, _db.ingredients);
  $$SubstitutionsTableTableManager get substitutions =>
      $$SubstitutionsTableTableManager(_db, _db.substitutions);
  $$ComponentsTableTableManager get components =>
      $$ComponentsTableTableManager(_db, _db.components);
  $$DishesTableTableManager get dishes =>
      $$DishesTableTableManager(_db, _db.dishes);
  $$PlanEntriesTableTableManager get planEntries =>
      $$PlanEntriesTableTableManager(_db, _db.planEntries);
  $$ShoppingItemsTableTableManager get shoppingItems =>
      $$ShoppingItemsTableTableManager(_db, _db.shoppingItems);
  $$PantryStocksTableTableManager get pantryStocks =>
      $$PantryStocksTableTableManager(_db, _db.pantryStocks);
  $$FreezerBagsTableTableManager get freezerBags =>
      $$FreezerBagsTableTableManager(_db, _db.freezerBags);
  $$PrepSessionsTableTableManager get prepSessions =>
      $$PrepSessionsTableTableManager(_db, _db.prepSessions);
  $$PrepBatchesTableTableManager get prepBatches =>
      $$PrepBatchesTableTableManager(_db, _db.prepBatches);
  $$RatingsTableTableManager get ratings =>
      $$RatingsTableTableManager(_db, _db.ratings);
  $$WeighInsTableTableManager get weighIns =>
      $$WeighInsTableTableManager(_db, _db.weighIns);
  $$DailyMetricsTableTableManager get dailyMetrics =>
      $$DailyMetricsTableTableManager(_db, _db.dailyMetrics);
  $$ExercisesTableTableManager get exercises =>
      $$ExercisesTableTableManager(_db, _db.exercises);
  $$ProgramsTableTableManager get programs =>
      $$ProgramsTableTableManager(_db, _db.programs);
  $$WorkoutSessionsTableTableManager get workoutSessions =>
      $$WorkoutSessionsTableTableManager(_db, _db.workoutSessions);
  $$WorkoutSetsTableTableManager get workoutSets =>
      $$WorkoutSetsTableTableManager(_db, _db.workoutSets);
  $$ImportJobsTableTableManager get importJobs =>
      $$ImportJobsTableTableManager(_db, _db.importJobs);
  $$CoachNotesTableTableManager get coachNotes =>
      $$CoachNotesTableTableManager(_db, _db.coachNotes);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
}
