import 'dart:convert';

import 'package:life_app/services/db/row_codec.dart';

/// Stored Life Buddy state. There is only one row, with id 0.
class LifeBuddyStateLocal {
  static const String entityName = 'LifeBuddyStateLocal';
  static const String table = 'life_buddy_state';

  int id = 0;

  int level = 1;

  double experience = 0;

  String mood = 'steady';

  List<EquippedSlot> equippedSlots = [];

  DateTime createdAt = DateTime.now().toUtc();

  DateTime updatedAt = DateTime.now().toUtc();

  Map<String, Object?> toRow() => {
    'id': id,
    'level': level,
    'experience': experience,
    'mood': mood,
    'equipped_slots': jsonEncode([
      for (final slot in equippedSlots) slot.toJson(),
    ]),
    'created_at': RowCodec.dateToDb(createdAt),
    'updated_at': RowCodec.dateToDb(updatedAt),
  };

  static LifeBuddyStateLocal fromRow(Map<String, Object?> row) {
    final slots = row['equipped_slots'];
    return LifeBuddyStateLocal()
      ..id = RowCodec.intFromDb(row['id'])
      ..level = RowCodec.intFromDb(row['level'], 1)
      ..experience = RowCodec.doubleFromDb(row['experience'])
      ..mood = row['mood'] as String? ?? 'steady'
      ..equippedSlots = slots == null
          ? []
          : [
              for (final item in jsonDecode(slots as String) as List)
                EquippedSlot.fromJson(Map<String, Object?>.from(item as Map)),
            ]
      ..createdAt = RowCodec.dateFromDb(row['created_at'])
      ..updatedAt = RowCodec.dateFromDb(row['updated_at']);
  }
}

class EquippedSlot {
  late String slot;
  late String itemId;

  Map<String, Object?> toJson() => {'slot': slot, 'itemId': itemId};

  static EquippedSlot fromJson(Map<String, Object?> json) => EquippedSlot()
    ..slot = json['slot'] as String
    ..itemId = json['itemId'] as String;
}
