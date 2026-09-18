import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/models/community_challenge.dart';

void main() {
  group('CommunityChallenge.fromFirestore', () {
    test('falls back safely when document fields are malformed', () {
      final challenge = CommunityChallenge.fromFirestore('  challenge-id  ', {
        'title': 123,
        'description': null,
        'template': 'not-a-template',
        'startDate': 'invalid-date',
        'endDate': Timestamp.fromDate(DateTime(2026, 1, 3)),
        'goalMinutesPerDay': -5,
        'privacy': 'not-privacy',
        'status': 'not-status',
        'ownerId': 99,
        'members': const [
          {'id': '   ', 'displayName': ''},
          <String, Object>{
            'id': ' user-1 ',
            'displayName': ' Alice ',
            'focusMinutes': '12',
            'restMinutes': -1,
            'joinedAt': '2026-01-02T03:04:05Z',
            'completed': 'true',
            'avatarUrl': ' https://cdn.example.com/u1.png ',
            'premiumTier': 'PRO',
          },
        ],
        'inviteCode': '   ',
        'memberIds': const ['', ' user-1 ', 'user-1', 3],
      });

      expect(challenge.id, 'challenge-id');
      expect(challenge.title, 'Untitled Challenge');
      expect(challenge.description, '');
      expect(challenge.template, ChallengeTemplate.focusSprint);
      expect(challenge.goalMinutesPerDay, 1);
      expect(challenge.privacy, ChallengePrivacy.private);
      expect(challenge.status, ChallengeStatus.active);
      expect(challenge.ownerId, '');
      expect(challenge.inviteCode, isNull);

      expect(challenge.members, isEmpty);

      expect(challenge.memberIds, ['user-1']);
    });

    test('keeps memberIds empty when memberIds field is missing', () {
      final challenge = CommunityChallenge.fromFirestore('id-1', {
        'title': 'Title',
        'description': 'Desc',
        'template': ChallengeTemplate.restReset.name,
        'startDate': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'endDate': Timestamp.fromDate(DateTime(2026, 1, 2)),
        'goalMinutesPerDay': 10,
        'privacy': ChallengePrivacy.public.name,
        'status': ChallengeStatus.active.name,
        'ownerId': 'owner',
        'members': const [
          {'id': 'owner', 'displayName': 'Owner'},
          {'id': 'member-1', 'displayName': 'Member 1'},
        ],
      });

      expect(challenge.memberIds, isEmpty);
      expect(challenge.members, isEmpty);
    });
  });

  group('CommunityChallenge.toFirestore', () {
    test('serializes memberIds only and excludes root members array', () {
      final challenge = CommunityChallenge(
        id: 'id-2',
        title: 'Title',
        description: 'Desc',
        template: ChallengeTemplate.focusSprint,
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 1, 2),
        goalMinutesPerDay: 20,
        privacy: ChallengePrivacy.private,
        status: ChallengeStatus.active,
        ownerId: 'owner',
        members: const [
          ChallengeMember(id: 'owner', displayName: 'Owner'),
        ],
        memberIds: const [' owner ', '', 'owner', 'member-1'],
      );

      final data = challenge.toFirestore();
      expect(data.containsKey('members'), isFalse);
      expect(data['memberIds'], ['owner', 'member-1']);
    });
  });

  group('ChallengeMember.fromFirestore', () {
    test('sanitizes empty name and non-positive values', () {
      final member = ChallengeMember.fromFirestore(const {
        'id': ' user-id ',
        'displayName': '   ',
        'focusMinutes': -100,
        'restMinutes': -10,
        'completed': 'false',
        'isPremium': true,
      });

      expect(member.id, 'user-id');
      expect(member.displayName, 'Unknown');
      expect(member.focusMinutes, 0);
      expect(member.restMinutes, 0);
      expect(member.completed, isFalse);
      expect(member.avatarUrl, isNull);
      expect(member.premiumTier, 'premium');
    });
  });
}
