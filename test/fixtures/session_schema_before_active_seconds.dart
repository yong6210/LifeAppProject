// Historical schema fixture: verifies additive migration with real Isar files.
// GENERATED CODE - DO NOT MODIFY BY HAND

import 'package:isar/isar.dart';
import 'package:life_app/models/session.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

const legacySessionSchema = CollectionSchema(
  name: r'Session',
  id: 4817823809690647594,
  properties: {
    r'createdAt': PropertySchema(
      id: 0,
      name: r'createdAt',
      type: IsarType.dateTime,
    ),
    r'deviceId': PropertySchema(
      id: 1,
      name: r'deviceId',
      type: IsarType.string,
    ),
    r'endedAt': PropertySchema(
      id: 2,
      name: r'endedAt',
      type: IsarType.dateTime,
    ),
    r'localDate': PropertySchema(
      id: 3,
      name: r'localDate',
      type: IsarType.dateTime,
    ),
    r'navigatorRouteId': PropertySchema(
      id: 4,
      name: r'navigatorRouteId',
      type: IsarType.string,
    ),
    r'navigatorTargetType': PropertySchema(
      id: 5,
      name: r'navigatorTargetType',
      type: IsarType.string,
    ),
    r'navigatorTargetValue': PropertySchema(
      id: 6,
      name: r'navigatorTargetValue',
      type: IsarType.double,
    ),
    r'navigatorVoiceEnabled': PropertySchema(
      id: 7,
      name: r'navigatorVoiceEnabled',
      type: IsarType.bool,
    ),
    r'note': PropertySchema(id: 8, name: r'note', type: IsarType.string),
    r'startedAt': PropertySchema(
      id: 9,
      name: r'startedAt',
      type: IsarType.dateTime,
    ),
    r'tags': PropertySchema(id: 10, name: r'tags', type: IsarType.stringList),
    r'type': PropertySchema(id: 11, name: r'type', type: IsarType.string),
    r'updatedAt': PropertySchema(
      id: 12,
      name: r'updatedAt',
      type: IsarType.dateTime,
    ),
  },
  estimateSize: _sessionEstimateSize,
  serialize: _sessionSerialize,
  deserialize: _sessionDeserialize,
  deserializeProp: _sessionDeserializeProp,
  idName: r'id',
  indexes: {
    r'type': IndexSchema(
      id: 5117122708147080838,
      name: r'type',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'type',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'startedAt': IndexSchema(
      id: 8114395319341636597,
      name: r'startedAt',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'startedAt',
          type: IndexType.value,
          caseSensitive: false,
        ),
      ],
    ),
    r'localDate': IndexSchema(
      id: 2744483300516138583,
      name: r'localDate',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'localDate',
          type: IndexType.value,
          caseSensitive: false,
        ),
      ],
    ),
    r'deviceId': IndexSchema(
      id: 4442814072367132509,
      name: r'deviceId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'deviceId',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'navigatorRouteId': IndexSchema(
      id: -6308522512525611428,
      name: r'navigatorRouteId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'navigatorRouteId',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
  },
  links: {},
  embeddedSchemas: {},
  getId: _sessionGetId,
  getLinks: _sessionGetLinks,
  attach: _sessionAttach,
  version: '3.1.0+1',
);

int _sessionEstimateSize(
  Session object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.deviceId.length * 3;
  {
    final value = object.navigatorRouteId;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  {
    final value = object.navigatorTargetType;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  {
    final value = object.note;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.tags.length * 3;
  {
    for (var i = 0; i < object.tags.length; i++) {
      final value = object.tags[i];
      bytesCount += value.length * 3;
    }
  }
  bytesCount += 3 + object.type.length * 3;
  return bytesCount;
}

void _sessionSerialize(
  Session object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeDateTime(offsets[0], object.createdAt);
  writer.writeString(offsets[1], object.deviceId);
  writer.writeDateTime(offsets[2], object.endedAt);
  writer.writeDateTime(offsets[3], object.localDate);
  writer.writeString(offsets[4], object.navigatorRouteId);
  writer.writeString(offsets[5], object.navigatorTargetType);
  writer.writeDouble(offsets[6], object.navigatorTargetValue);
  writer.writeBool(offsets[7], object.navigatorVoiceEnabled);
  writer.writeString(offsets[8], object.note);
  writer.writeDateTime(offsets[9], object.startedAt);
  writer.writeStringList(offsets[10], object.tags);
  writer.writeString(offsets[11], object.type);
  writer.writeDateTime(offsets[12], object.updatedAt);
}

Session _sessionDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = Session();
  object.createdAt = reader.readDateTime(offsets[0]);
  object.deviceId = reader.readString(offsets[1]);
  object.endedAt = reader.readDateTimeOrNull(offsets[2]);
  object.id = id;
  object.localDate = reader.readDateTime(offsets[3]);
  object.navigatorRouteId = reader.readStringOrNull(offsets[4]);
  object.navigatorTargetType = reader.readStringOrNull(offsets[5]);
  object.navigatorTargetValue = reader.readDoubleOrNull(offsets[6]);
  object.navigatorVoiceEnabled = reader.readBoolOrNull(offsets[7]);
  object.note = reader.readStringOrNull(offsets[8]);
  object.startedAt = reader.readDateTime(offsets[9]);
  object.tags = reader.readStringList(offsets[10]) ?? [];
  object.type = reader.readString(offsets[11]);
  object.updatedAt = reader.readDateTime(offsets[12]);
  return object;
}

P _sessionDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readDateTime(offset)) as P;
    case 1:
      return (reader.readString(offset)) as P;
    case 2:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 3:
      return (reader.readDateTime(offset)) as P;
    case 4:
      return (reader.readStringOrNull(offset)) as P;
    case 5:
      return (reader.readStringOrNull(offset)) as P;
    case 6:
      return (reader.readDoubleOrNull(offset)) as P;
    case 7:
      return (reader.readBoolOrNull(offset)) as P;
    case 8:
      return (reader.readStringOrNull(offset)) as P;
    case 9:
      return (reader.readDateTime(offset)) as P;
    case 10:
      return (reader.readStringList(offset) ?? []) as P;
    case 11:
      return (reader.readString(offset)) as P;
    case 12:
      return (reader.readDateTime(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _sessionGetId(Session object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _sessionGetLinks(Session object) {
  return [];
}

void _sessionAttach(IsarCollection<dynamic> col, Id id, Session object) {
  object.id = id;
}
