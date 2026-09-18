import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/community/community_repository.dart';
import 'package:life_app/models/community_challenge.dart';

void main() {
  group('CommunityRepository', () {
    late FakeFirebaseFirestore firestore;
    late CommunityRepository repository;

    setUp(() {
      firestore = FakeFirebaseFirestore();
      repository = CommunityRepository(firestore);
    });

    test('createChallenge normalizes members and trims challenge id', () async {
      final challenge = _buildChallenge(
        id: '  challenge_1  ',
        members: [
          const ChallengeMember(
            id: ' owner ',
            displayName: '   ',
            focusMinutes: -5,
            restMinutes: -1,
            avatarUrl: ' https://cdn.example.com/owner.png ',
            premiumTier: 'PRO',
          ),
          const ChallengeMember(
            id: 'owner',
            displayName: 'Duplicated Owner',
          ),
          const ChallengeMember(
            id: ' member-2 ',
            displayName: ' Member Two ',
            focusMinutes: 30,
            premiumTier: 'unknown-tier',
          ),
          const ChallengeMember(
            id: '',
            displayName: 'No Id',
          ),
        ],
      );

      await repository.createChallenge(challenge);

      final stored =
          await firestore.collection('challenges').doc('challenge_1').get();
      expect(stored.exists, isTrue);
      final data = stored.data()!;
      final memberIds = (data['memberIds'] as List<dynamic>).cast<String>();

      expect(data.containsKey('members'), isFalse);
      expect(memberIds, ['owner', 'member-2']);

      final ownerMember = await firestore
          .collection('challenges')
          .doc('challenge_1')
          .collection('members')
          .doc('owner')
          .get();
      expect(ownerMember.exists, isTrue);
      expect(ownerMember.data()?['displayName'], 'Unknown');
      expect(ownerMember.data()?['focusMinutes'], 0);
      expect(ownerMember.data()?['restMinutes'], 0);
      expect(
        ownerMember.data()?['avatarUrl'],
        'https://cdn.example.com/owner.png',
      );
      expect(ownerMember.data()?['premiumTier'], 'premium');

      final memberTwo = await firestore
          .collection('challenges')
          .doc('challenge_1')
          .collection('members')
          .doc('member-2')
          .get();
      expect(memberTwo.exists, isTrue);
      expect(memberTwo.data()?['displayName'], 'Member Two');
      expect(memberTwo.data()?['premiumTier'], 'free');

      final rawIdDoc =
          await firestore.collection('challenges').doc('  challenge_1  ').get();
      expect(rawIdDoc.exists, isFalse);
    });

    test('createChallenge throws when owner is not in members', () async {
      final challenge = _buildChallenge(
        ownerId: 'owner',
        members: const [
          ChallengeMember(id: 'someone-else', displayName: 'Other'),
        ],
      );

      await expectLater(
        repository.createChallenge(challenge),
        throwsA(isA<StateError>()),
      );
    });

    test('joinChallenge throws when challenge does not exist', () async {
      await expectLater(
        repository.joinChallenge(
          'missing-challenge',
          const ChallengeMember(id: 'u1', displayName: 'User'),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test(
        'joinChallenge does not fallback to root members when subcollection is missing',
        () async {
      final now = Timestamp.fromDate(DateTime(2026, 1, 1));
      await firestore.collection('challenges').doc('legacy-mutation').set({
        'title': 'Legacy challenge',
        'description': 'root members only',
        'template': ChallengeTemplate.focusSprint.name,
        'startDate': now,
        'endDate': now,
        'goalMinutesPerDay': 20,
        'privacy': ChallengePrivacy.private.name,
        'status': ChallengeStatus.active.name,
        'ownerId': 'owner',
        'memberIds': const ['owner'],
        'members': const [
          {'id': 'owner', 'displayName': 'Legacy Owner'},
        ],
      });

      await expectLater(
        repository.joinChallenge(
          'legacy-mutation',
          const ChallengeMember(id: 'member-2', displayName: 'Member Two'),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('joinChallenge writes subcollection member and updates memberIds',
        () async {
      await repository.createChallenge(_buildChallenge(id: 'challenge-join'));

      await repository.joinChallenge(
        'challenge-join',
        const ChallengeMember(
          id: ' member-2 ',
          displayName: ' Member Two ',
          premiumTier: 'PRO',
        ),
      );

      final challengeData =
          (await firestore.collection('challenges').doc('challenge-join').get())
              .data()!;
      expect(
        (challengeData['memberIds'] as List<dynamic>).cast<String>(),
        ['owner', 'member-1', 'member-2'],
      );
      expect(challengeData.containsKey('members'), isFalse);

      final memberDoc = await firestore
          .collection('challenges')
          .doc('challenge-join')
          .collection('members')
          .doc('member-2')
          .get();
      expect(memberDoc.exists, isTrue);
      expect(memberDoc.data()?['displayName'], 'Member Two');
      expect(memberDoc.data()?['premiumTier'], 'premium');
    });

    test('getChallengeByInviteCode only returns codeInvite challenges',
        () async {
      await repository.createChallenge(
        _buildChallenge(
          id: 'private',
          privacy: ChallengePrivacy.private,
          inviteCode: 'INV123',
        ),
      );
      await repository.createChallenge(
        _buildChallenge(
          id: 'code-invite',
          privacy: ChallengePrivacy.codeInvite,
          inviteCode: 'AB12CD',
        ),
      );

      final privateResult = await repository.getChallengeByInviteCode('INV123');
      final inviteResult =
          await repository.getChallengeByInviteCode('  ab12cd  ');

      expect(privateResult, isNull);
      expect(inviteResult?.id, 'code-invite');
    });

    test('prefers members subcollection snapshot when available', () async {
      await repository.createChallenge(
        _buildChallenge(
          id: 'challenge-sub-members',
          inviteCode: 'SUB123',
          privacy: ChallengePrivacy.codeInvite,
        ),
      );

      await firestore
          .collection('challenges')
          .doc('challenge-sub-members')
          .collection('members')
          .doc('owner')
          .set({
        'id': 'owner',
        'displayName': 'Owner From Subcollection',
        'focusMinutes': 55,
        'restMinutes': 12,
        'completed': false,
        'premiumTier': 'premium',
      });
      await firestore
          .collection('challenges')
          .doc('challenge-sub-members')
          .collection('members')
          .doc('member-1')
          .set({
        'id': 'member-1',
        'displayName': 'Member One Sub',
        'focusMinutes': 31,
        'restMinutes': 4,
        'completed': false,
        'premiumTier': 'free',
      });

      final byInvite = await repository.getChallengeByInviteCode('sub123');
      expect(byInvite, isNotNull);
      expect(byInvite!.members, hasLength(2));
      final byInviteOwner = byInvite.members.firstWhere((m) => m.id == 'owner');
      expect(byInviteOwner.displayName, 'Owner From Subcollection');
      expect(byInviteOwner.focusMinutes, 55);

      final streamResult = await repository.getChallenges('owner').first;
      expect(streamResult, hasLength(1));
      expect(streamResult.first.id, 'challenge-sub-members');
      final streamOwner =
          streamResult.first.members.firstWhere((m) => m.id == 'owner');
      expect(streamOwner.displayName, 'Owner From Subcollection');
    });

    test('does not fallback to root members when subcollection is empty',
        () async {
      final now = Timestamp.fromDate(DateTime(2026, 1, 1));
      await firestore.collection('challenges').doc('legacy-only-members').set({
        'title': 'Legacy challenge',
        'description': 'legacy root members only',
        'template': ChallengeTemplate.focusSprint.name,
        'startDate': now,
        'endDate': now,
        'goalMinutesPerDay': 20,
        'privacy': ChallengePrivacy.codeInvite.name,
        'status': ChallengeStatus.active.name,
        'ownerId': 'owner',
        'inviteCode': 'LEG123',
        'memberIds': const ['owner'],
        'members': const [
          {'id': 'owner', 'displayName': 'Legacy Owner'},
        ],
      });

      final byInvite = await repository.getChallengeByInviteCode('leg123');
      expect(byInvite, isNotNull);
      expect(byInvite!.memberIds, ['owner']);
      expect(byInvite.members, isEmpty);

      final streamResult = await repository.getChallenges('owner').first;
      expect(streamResult, hasLength(1));
      expect(streamResult.first.id, 'legacy-only-members');
      expect(streamResult.first.memberIds, ['owner']);
      expect(streamResult.first.members, isEmpty);
    });

    test('leaveChallenge throws when member is not part of challenge',
        () async {
      await repository.createChallenge(_buildChallenge(id: 'challenge-2'));

      await expectLater(
        repository.leaveChallenge('challenge-2', 'missing-member'),
        throwsA(isA<StateError>()),
      );
    });

    test('leaveChallenge removes subcollection member and updates memberIds',
        () async {
      await repository.createChallenge(_buildChallenge(id: 'challenge-leave'));

      await repository.leaveChallenge('challenge-leave', 'member-1');

      final challengeData = (await firestore
              .collection('challenges')
              .doc('challenge-leave')
              .get())
          .data()!;
      expect(
        (challengeData['memberIds'] as List<dynamic>).cast<String>(),
        ['owner'],
      );
      expect(challengeData.containsKey('members'), isFalse);

      final memberDoc = await firestore
          .collection('challenges')
          .doc('challenge-leave')
          .collection('members')
          .doc('member-1')
          .get();
      expect(memberDoc.exists, isFalse);
    });

    test('updateProgress validates inputs and member existence', () async {
      await repository.createChallenge(_buildChallenge(id: 'challenge-3'));

      await expectLater(
        repository.updateProgress(
          challengeId: 'challenge-3',
          memberId: 'owner',
          focusMinutes: -10,
        ),
        throwsA(isA<ArgumentError>()),
      );

      await expectLater(
        repository.updateProgress(
          challengeId: 'challenge-3',
          memberId: 'missing-member',
          focusMinutes: 20,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('updateProgress updates member subcollection document', () async {
      await repository
          .createChallenge(_buildChallenge(id: 'challenge-progress'));

      await repository.updateProgress(
        challengeId: 'challenge-progress',
        memberId: 'owner',
        focusMinutes: 42,
      );

      final ownerDoc = await firestore
          .collection('challenges')
          .doc('challenge-progress')
          .collection('members')
          .doc('owner')
          .get();
      expect(ownerDoc.exists, isTrue);
      expect(ownerDoc.data()?['focusMinutes'], 42);

      final challengeData = (await firestore
              .collection('challenges')
              .doc('challenge-progress')
              .get())
          .data()!;
      expect(challengeData.containsKey('members'), isFalse);
    });
  });
}

CommunityChallenge _buildChallenge({
  String id = 'challenge-default',
  String ownerId = 'owner',
  List<ChallengeMember>? members,
  ChallengePrivacy privacy = ChallengePrivacy.private,
  String? inviteCode,
}) {
  final now = DateTime(2026, 1, 1);
  return CommunityChallenge(
    id: id,
    title: 'Test Challenge',
    description: 'Description',
    template: ChallengeTemplate.focusSprint,
    startDate: now,
    endDate: now.add(const Duration(days: 7)),
    goalMinutesPerDay: 25,
    privacy: privacy,
    status: ChallengeStatus.active,
    ownerId: ownerId,
    members: members ??
        const [
          ChallengeMember(id: 'owner', displayName: 'Owner'),
          ChallengeMember(id: 'member-1', displayName: 'Member One'),
        ],
    inviteCode: inviteCode,
  );
}
