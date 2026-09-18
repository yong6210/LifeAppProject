import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/models/community_challenge.dart';
import 'package:life_app/providers/online_services_policy.dart';

class CommunityRepository {
  CommunityRepository(this._firestore);

  final FirebaseFirestore _firestore;

  static const String _challengesPath = 'challenges';
  static const String _membersSubcollection = 'members';

  List<String> _normalizeMemberIds(Iterable<dynamic> values) {
    final seen = <String>{};
    final normalized = <String>[];
    for (final value in values) {
      if (value is! String) {
        continue;
      }
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      if (seen.add(trimmed)) {
        normalized.add(trimmed);
      }
    }
    return normalized;
  }

  Future<List<ChallengeMember>> _loadMembersForMutation({
    required Transaction transaction,
    required DocumentReference<Map<String, dynamic>> challengeRef,
    required List<String> memberIds,
  }) async {
    final members = <ChallengeMember>[];
    for (final memberId in memberIds) {
      final memberSnapshot = await transaction.get(
        challengeRef.collection(_membersSubcollection).doc(memberId),
      );
      if (!memberSnapshot.exists) {
        continue;
      }
      final data = memberSnapshot.data();
      if (data == null) {
        continue;
      }
      final memberData = Map<String, dynamic>.from(data);
      memberData.putIfAbsent('id', () => memberSnapshot.id);
      members.add(ChallengeMember.fromFirestore(memberData));
    }
    return _normalizeMembers(members);
  }

  Future<void> _updateMembers(
    String challengeId,
    List<ChallengeMember> Function(List<ChallengeMember> members) update,
  ) async {
    final normalizedChallengeId = challengeId.trim();
    if (normalizedChallengeId.isEmpty) {
      throw ArgumentError.value(
          challengeId, 'challengeId', 'must not be empty');
    }

    final docRef = _firestore
        .collection(_challengesPath)
        .doc(normalizedChallengeId)
        .withConverter<Map<String, dynamic>>(
          fromFirestore: (snapshot, _) =>
              Map<String, dynamic>.from(snapshot.data() ?? const {}),
          toFirestore: (value, _) => value,
        );

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw StateError('Challenge not found: $normalizedChallengeId');
      }
      final data = snapshot.data();
      if (data == null) {
        throw StateError('Challenge data missing: $normalizedChallengeId');
      }

      final challenge = CommunityChallenge.fromFirestore(snapshot.id, data);
      final currentMemberIds = _normalizeMemberIds(
        data['memberIds'] is List
            ? data['memberIds'] as List
            : const <dynamic>[],
      );
      final mutationBaseMembers = await _loadMembersForMutation(
        transaction: transaction,
        challengeRef: docRef,
        memberIds: currentMemberIds,
      );

      final baseMembers = mutationBaseMembers;
      if (baseMembers.isEmpty) {
        throw StateError(
          'Challenge members unavailable for mutation: $normalizedChallengeId',
        );
      }

      final updatedMembers = _normalizeMembers(update([...baseMembers]));
      if (updatedMembers.isEmpty) {
        throw StateError(
          'Challenge must keep at least one member: $normalizedChallengeId',
        );
      }
      final hasOwner = updatedMembers.any(
        (member) => member.id == challenge.ownerId,
      );
      if (!hasOwner) {
        throw StateError(
          'Challenge owner must remain a member: $normalizedChallengeId',
        );
      }

      final nextMemberIds = updatedMembers.map((member) => member.id).toList();
      transaction.update(docRef, {
        'memberIds': nextMemberIds,
      });

      for (final member in updatedMembers) {
        transaction.set(
          docRef.collection(_membersSubcollection).doc(member.id),
          member.toFirestore(),
          SetOptions(merge: true),
        );
      }

      final previousIds = <String>{...currentMemberIds};
      final nextIdSet = nextMemberIds.toSet();
      for (final removedId in previousIds.difference(nextIdSet)) {
        transaction
            .delete(docRef.collection(_membersSubcollection).doc(removedId));
      }
    });
  }

  ChallengeMember _normalizeMember(ChallengeMember member) {
    final normalizedDisplayName = member.displayName.trim();
    final normalizedAvatarUrl = _normalizeAvatarUrl(member.avatarUrl);
    return ChallengeMember(
      id: member.id.trim(),
      displayName:
          normalizedDisplayName.isEmpty ? 'Unknown' : normalizedDisplayName,
      focusMinutes: member.focusMinutes < 0 ? 0 : member.focusMinutes,
      restMinutes: member.restMinutes < 0 ? 0 : member.restMinutes,
      joinedAt: member.joinedAt,
      completed: member.completed,
      avatarUrl: normalizedAvatarUrl,
      premiumTier: _normalizePremiumTier(member.premiumTier),
    );
  }

  List<ChallengeMember> _normalizeMembers(List<ChallengeMember> members) {
    final seen = <String>{};
    final uniqueMembers = <ChallengeMember>[];
    for (final member in members) {
      final normalized = _normalizeMember(member);
      if (normalized.id.isEmpty) {
        continue;
      }
      if (seen.add(normalized.id)) {
        uniqueMembers.add(normalized);
      }
    }
    return uniqueMembers;
  }

  String? _normalizeAvatarUrl(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String _normalizePremiumTier(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'premium' ||
        normalized == 'pro' ||
        normalized == 'plus') {
      return 'premium';
    }
    return 'free';
  }

  Future<List<ChallengeMember>> _loadMembersFromSubcollection(
    String challengeId,
  ) async {
    try {
      final snapshot = await _firestore
          .collection(_challengesPath)
          .doc(challengeId)
          .collection(_membersSubcollection)
          .get();
      if (snapshot.docs.isEmpty) {
        return const <ChallengeMember>[];
      }
      final members = snapshot.docs.map((doc) {
        final data = Map<String, dynamic>.from(doc.data());
        data.putIfAbsent('id', () => doc.id);
        return ChallengeMember.fromFirestore(data);
      }).toList();
      return _normalizeMembers(members);
    } catch (_) {
      return const <ChallengeMember>[];
    }
  }

  Future<CommunityChallenge> _hydrateWithSubcollectionMembers(
    CommunityChallenge challenge,
  ) async {
    final subcollectionMembers = await _loadMembersFromSubcollection(
      challenge.id,
    );
    return challenge.copyWith(
      members: subcollectionMembers,
      memberIds: challenge.memberIds,
    );
  }

  Stream<List<CommunityChallenge>> getChallenges(String userId) {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      return Stream.value([]);
    }
    return _firestore
        .collection(_challengesPath)
        .where('memberIds', arrayContains: normalizedUserId)
        .snapshots()
        .asyncMap((snapshot) async {
      final challenges = await Future.wait(
        snapshot.docs.map((doc) async {
          final challenge =
              CommunityChallenge.fromFirestore(doc.id, doc.data());
          return _hydrateWithSubcollectionMembers(challenge);
        }),
      );
      return challenges;
    });
  }

  Future<CommunityChallenge?> getChallengeByInviteCode(String code) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      return null;
    }

    final snapshot = await _firestore
        .collection(_challengesPath)
        .where('inviteCode', isEqualTo: normalizedCode)
        .where('privacy', isEqualTo: ChallengePrivacy.codeInvite.name)
        .limit(1)
        .get();

    if (snapshot.docs.isNotEmpty) {
      final doc = snapshot.docs.first;
      final challenge = CommunityChallenge.fromFirestore(doc.id, doc.data());
      return _hydrateWithSubcollectionMembers(challenge);
    }
    return null;
  }

  Future<void> createChallenge(CommunityChallenge challenge) async {
    final normalizedChallengeId = challenge.id.trim();
    if (normalizedChallengeId.isEmpty) {
      throw ArgumentError.value(
          challenge.id, 'challenge.id', 'must not be empty');
    }

    final normalizedMembers = _normalizeMembers([...challenge.members]);
    if (normalizedMembers.isEmpty) {
      throw StateError('Challenge must contain at least one member');
    }
    if (!normalizedMembers.any((member) => member.id == challenge.ownerId)) {
      throw StateError('Challenge owner must be part of members');
    }

    final normalizedChallenge = challenge.copyWith(
      members: normalizedMembers,
      memberIds: normalizedMembers.map((member) => member.id).toList(),
    );
    final challengeRef =
        _firestore.collection(_challengesPath).doc(normalizedChallengeId);
    final batch = _firestore.batch();
    batch.set(challengeRef, normalizedChallenge.toFirestore());
    for (final member in normalizedMembers) {
      batch.set(
        challengeRef.collection(_membersSubcollection).doc(member.id),
        member.toFirestore(),
      );
    }
    await batch.commit();
  }

  Future<void> joinChallenge(String challengeId, ChallengeMember member) async {
    final normalizedMember = _normalizeMember(member);
    if (normalizedMember.id.isEmpty) {
      throw ArgumentError.value(member.id, 'member.id', 'must not be empty');
    }

    await _updateMembers(challengeId, (members) {
      final exists =
          members.any((existing) => existing.id == normalizedMember.id);
      if (!exists) {
        members.add(normalizedMember);
      }
      return members;
    });
  }

  Future<void> leaveChallenge(String challengeId, String memberId) async {
    final normalizedMemberId = memberId.trim();
    if (normalizedMemberId.isEmpty) {
      throw ArgumentError.value(memberId, 'memberId', 'must not be empty');
    }

    await _updateMembers(
      challengeId,
      (members) {
        final updated =
            members.where((member) => member.id != normalizedMemberId).toList();
        if (updated.length == members.length) {
          throw StateError(
            'Member not found in challenge: $normalizedMemberId',
          );
        }
        return updated;
      },
    );
  }

  Future<void> updateProgress({
    required String challengeId,
    required String memberId,
    int? focusMinutes,
  }) async {
    final normalizedMemberId = memberId.trim();
    if (normalizedMemberId.isEmpty) {
      throw ArgumentError.value(memberId, 'memberId', 'must not be empty');
    }
    if (focusMinutes != null && focusMinutes < 0) {
      throw ArgumentError.value(
        focusMinutes,
        'focusMinutes',
        'must be greater than or equal to 0',
      );
    }

    await _updateMembers(challengeId, (members) {
      var matched = false;
      final updatedMembers = members.map((member) {
        if (member.id != normalizedMemberId) {
          return member;
        }
        matched = true;
        return member.copyWith(
          focusMinutes: focusMinutes ?? member.focusMinutes,
        );
      }).toList();
      if (!matched) {
        throw StateError(
          'Member not found in challenge: $normalizedMemberId',
        );
      }
      return updatedMembers;
    });
  }
}

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final communityRepositoryProvider = Provider<CommunityRepository>((ref) {
  if (!ref.watch(onlineServicesPolicyProvider).communityEnabled) {
    throw UnsupportedError('Online community is disabled in this build.');
  }
  return CommunityRepository(ref.watch(firestoreProvider));
});
