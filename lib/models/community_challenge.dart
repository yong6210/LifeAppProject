import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum ChallengePrivacy { private, codeInvite, public }

enum ChallengeStatus { upcoming, active, completed }

enum ChallengeTemplate { focusSprint, restReset, sleepWindDown }

class ChallengeMember extends Equatable {
  const ChallengeMember({
    required this.id,
    required this.displayName,
    this.focusMinutes = 0,
    this.restMinutes = 0,
    this.joinedAt,
    this.completed = false,
    this.avatarUrl,
    this.premiumTier = 'free',
  });

  final String id;
  final String displayName;
  final int focusMinutes;
  final int restMinutes;
  final DateTime? joinedAt;
  final bool completed;
  final String? avatarUrl;
  final String premiumTier;

  factory ChallengeMember.fromFirestore(Map<String, dynamic> data) {
    final id = _asString(data['id']).trim();
    final displayName = _asString(data['displayName']).trim();
    return ChallengeMember(
      id: id,
      displayName: displayName.isEmpty ? 'Unknown' : displayName,
      focusMinutes: _asNonNegativeInt(data['focusMinutes']),
      restMinutes: _asNonNegativeInt(data['restMinutes']),
      joinedAt: _asDateTimeOrNull(data['joinedAt']),
      completed: _asBool(data['completed']),
      avatarUrl: _asNullableNonEmptyString(data['avatarUrl']),
      premiumTier: _normalizePremiumTier(
        data['premiumTier'],
        legacyIsPremium: data['isPremium'],
      ),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'displayName': displayName,
      'focusMinutes': focusMinutes,
      'restMinutes': restMinutes,
      'joinedAt': joinedAt != null ? Timestamp.fromDate(joinedAt!) : null,
      'completed': completed,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'premiumTier': premiumTier,
    };
  }

  ChallengeMember copyWith({
    int? focusMinutes,
    int? restMinutes,
    bool? completed,
  }) {
    return ChallengeMember(
      id: id,
      displayName: displayName,
      focusMinutes: focusMinutes ?? this.focusMinutes,
      restMinutes: restMinutes ?? this.restMinutes,
      joinedAt: joinedAt,
      completed: completed ?? this.completed,
      avatarUrl: avatarUrl,
      premiumTier: premiumTier,
    );
  }

  @override
  List<Object?> get props => [
        id,
        displayName,
        focusMinutes,
        restMinutes,
        joinedAt,
        completed,
        avatarUrl,
        premiumTier,
      ];
}

class CommunityChallenge extends Equatable {
  const CommunityChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.template,
    required this.startDate,
    required this.endDate,
    required this.goalMinutesPerDay,
    required this.privacy,
    required this.status,
    required this.ownerId,
    required this.members,
    this.inviteCode,
    this.memberIds = const [],
  });

  final String id;
  final String title;
  final String description;
  final ChallengeTemplate template;
  final DateTime startDate;
  final DateTime endDate;
  final int goalMinutesPerDay;
  final ChallengePrivacy privacy;
  final ChallengeStatus status;
  final String ownerId;
  final List<ChallengeMember> members;
  final String? inviteCode;
  final List<String> memberIds;

  factory CommunityChallenge.fromFirestore(
      String id, Map<String, dynamic> data) {
    final now = DateTime.now();
    final ownerId = _asString(data['ownerId']).trim();
    final memberIds = _normalizeMemberIds(_asList(data['memberIds']));

    return CommunityChallenge(
      id: id.trim(),
      title: _fallbackIfEmpty(
          _asString(data['title']).trim(), 'Untitled Challenge'),
      description: _asString(data['description']).trim(),
      template: _parseEnumByName(
        ChallengeTemplate.values,
        _asString(data['template']),
        ChallengeTemplate.focusSprint,
      ),
      startDate: _asDateTime(data['startDate'], fallback: now),
      endDate: _asDateTime(data['endDate'], fallback: now),
      goalMinutesPerDay: _asPositiveInt(data['goalMinutesPerDay'], fallback: 1),
      privacy: _parseEnumByName(
        ChallengePrivacy.values,
        _asString(data['privacy']),
        ChallengePrivacy.private,
      ),
      status: _parseEnumByName(
        ChallengeStatus.values,
        _asString(data['status']),
        ChallengeStatus.active,
      ),
      ownerId: ownerId,
      members: const [],
      inviteCode: _asNullableNonEmptyString(data['inviteCode']),
      memberIds: memberIds,
    );
  }

  Map<String, dynamic> toFirestore() {
    final normalizedMemberIds = _normalizeMemberIds(memberIds);
    return {
      'title': title,
      'description': description,
      'template': template.name,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'goalMinutesPerDay': goalMinutesPerDay,
      'privacy': privacy.name,
      'status': status.name,
      'ownerId': ownerId,
      'inviteCode': inviteCode,
      'memberIds': normalizedMemberIds,
    };
  }

  CommunityChallenge copyWith({
    ChallengeStatus? status,
    List<ChallengeMember>? members,
    String? inviteCode,
    List<String>? memberIds,
  }) {
    final effectiveMembers = members ?? this.members;
    final effectiveMemberIds = _normalizeMemberIds(
      memberIds ??
          (members != null
              ? effectiveMembers.map((member) => member.id)
              : this.memberIds),
    );
    return CommunityChallenge(
      id: id,
      title: title,
      description: description,
      template: template,
      startDate: startDate,
      endDate: endDate,
      goalMinutesPerDay: goalMinutesPerDay,
      privacy: privacy,
      status: status ?? this.status,
      ownerId: ownerId,
      members: effectiveMembers,
      inviteCode: inviteCode ?? this.inviteCode,
      memberIds: effectiveMemberIds,
    );
  }

  /// Checks if the given userId is the owner of this challenge
  bool isOwnedBy(String userId) => ownerId == userId;

  bool get isActive => status == ChallengeStatus.active;

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        template,
        startDate,
        endDate,
        goalMinutesPerDay,
        privacy,
        status,
        ownerId,
        members,
        inviteCode,
        memberIds,
      ];
}

String _asString(dynamic value) => value is String ? value : '';

String _fallbackIfEmpty(String value, String fallback) {
  return value.isEmpty ? fallback : value;
}

String? _asNullableNonEmptyString(dynamic value) {
  final text = _asString(value).trim();
  return text.isEmpty ? null : text;
}

bool _asBool(dynamic value) {
  if (value is bool) {
    return value;
  }
  if (value is String) {
    return value.toLowerCase() == 'true';
  }
  return false;
}

String _normalizePremiumTier(dynamic raw, {dynamic legacyIsPremium}) {
  if (raw is bool) {
    return raw ? 'premium' : 'free';
  }
  if (raw is String) {
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'premium' ||
        normalized == 'pro' ||
        normalized == 'plus') {
      return 'premium';
    }
    if (normalized == 'free' || normalized == 'basic') {
      return 'free';
    }
  }

  if (legacyIsPremium is bool) {
    return legacyIsPremium ? 'premium' : 'free';
  }

  return 'free';
}

int _asNonNegativeInt(dynamic value) {
  final parsed = _asInt(value);
  return parsed < 0 ? 0 : parsed;
}

int _asPositiveInt(dynamic value, {required int fallback}) {
  final parsed = _asInt(value, fallback: fallback);
  return parsed <= 0 ? fallback : parsed;
}

int _asInt(dynamic value, {int fallback = 0}) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? fallback;
  }
  return fallback;
}

DateTime _asDateTime(dynamic value, {required DateTime fallback}) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value);
  }
  if (value is String) {
    return DateTime.tryParse(value) ?? fallback;
  }
  return fallback;
}

DateTime? _asDateTimeOrNull(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value);
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

List<dynamic> _asList(dynamic value) {
  return value is List ? value : const [];
}

List<String> _normalizeMemberIds(Iterable<dynamic> values) {
  final seen = <String>{};
  final ids = <String>[];
  for (final value in values) {
    if (value is! String) {
      continue;
    }
    final normalized = value.trim();
    if (normalized.isEmpty) {
      continue;
    }
    if (seen.add(normalized)) {
      ids.add(normalized);
    }
  }
  return ids;
}

T _parseEnumByName<T extends Enum>(List<T> values, String raw, T fallback) {
  for (final value in values) {
    if (value.name == raw) {
      return value;
    }
  }
  return fallback;
}
