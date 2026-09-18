import {readFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {
  RulesTestEnvironment,
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {doc, setDoc, writeBatch} from 'firebase/firestore';

const projectId = 'demo-life-app-rules-challenges';

function challengePayload(params: {
  ownerId: string;
  memberIds: string[];
  privacy?: 'private' | 'public' | 'codeInvite';
}) {
  const now = new Date('2026-03-07T00:00:00.000Z');
  return {
    title: 'Challenge',
    description: 'Rules test payload',
    template: 'focusSprint',
    startDate: now,
    endDate: now,
    goalMinutesPerDay: 20,
    privacy: params.privacy ?? 'private',
    status: 'active',
    ownerId: params.ownerId,
    memberIds: params.memberIds,
  };
}

function memberPayload(memberId: string, displayName = 'Member') {
  return {
    id: memberId,
    displayName,
    focusMinutes: 0,
    restMinutes: 0,
    joinedAt: new Date('2026-03-07T00:00:00.000Z'),
    completed: false,
    premiumTier: 'free',
  };
}

describe('firestore challenge rules', () => {
  let testEnv: RulesTestEnvironment;

  beforeAll(async () => {
    testEnv = await initializeTestEnvironment({
      projectId,
      firestore: {
        rules: readFileSync(
          resolve(__dirname, '../../firestore.rules'),
          'utf8',
        ),
      },
    });
  });

  afterEach(async () => {
    await testEnv.clearFirestore();
  });

  afterAll(async () => {
    await testEnv.cleanup();
  });

  it('allows challenge create without legacy members field', async () => {
    const ownerDb = testEnv.authenticatedContext('owner').firestore();

    await assertSucceeds(
      setDoc(
        doc(ownerDb, 'challenges/ch_1'),
        challengePayload({
          ownerId: 'owner',
          memberIds: ['owner'],
        }),
      ),
    );
  });

  it('denies challenge create when owner is missing from memberIds', async () => {
    const ownerDb = testEnv.authenticatedContext('owner').firestore();

    await assertFails(
      setDoc(
        doc(ownerDb, 'challenges/ch_1'),
        challengePayload({
          ownerId: 'owner',
          memberIds: ['member-1'],
        }),
      ),
    );
  });

  it('allows owner to write any challenge member snapshot', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1'),
        challengePayload({
          ownerId: 'owner',
          memberIds: ['owner', 'member-1'],
        }),
      );
    });

    const ownerDb = testEnv.authenticatedContext('owner').firestore();
    await assertSucceeds(
      setDoc(
        doc(ownerDb, 'challenges/ch_1/members/member-1'),
        memberPayload('member-1', 'Updated by owner'),
      ),
    );
  });

  it('allows member to write only their own challenge member snapshot', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1'),
        challengePayload({
          ownerId: 'owner',
          memberIds: ['owner', 'member-1'],
        }),
      );
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1/members/member-1'),
        memberPayload('member-1'),
      );
    });

    const memberDb = testEnv.authenticatedContext('member-1').firestore();
    await assertSucceeds(
      setDoc(
        doc(memberDb, 'challenges/ch_1/members/member-1'),
        memberPayload('member-1', 'Self update'),
      ),
    );

    await assertFails(
      setDoc(
        doc(memberDb, 'challenges/ch_1/members/owner'),
        memberPayload('owner', 'Illicit update'),
      ),
    );
  });

  it('allows member leave flow (challenge memberIds update + own member doc delete)', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1'),
        challengePayload({
          ownerId: 'owner',
          memberIds: ['owner', 'member-1'],
        }),
      );
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1/members/owner'),
        memberPayload('owner', 'Owner'),
      );
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1/members/member-1'),
        memberPayload('member-1', 'Member'),
      );
    });

    const memberDb = testEnv.authenticatedContext('member-1').firestore();
    const batch = writeBatch(memberDb);
    batch.update(
      doc(memberDb, 'challenges/ch_1'),
      {memberIds: ['owner']},
    );
    batch.delete(doc(memberDb, 'challenges/ch_1/members/member-1'));

    await assertSucceeds(batch.commit());
  });

  it('denies member snapshot write when target id is not in challenge memberIds', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1'),
        challengePayload({
          ownerId: 'owner',
          memberIds: ['owner'],
        }),
      );
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1/members/member-2'),
        memberPayload('member-2'),
      );
    });

    const ownerDb = testEnv.authenticatedContext('owner').firestore();
    await assertFails(
      setDoc(
        doc(ownerDb, 'challenges/ch_1/members/member-2'),
        memberPayload('member-2', 'Should be denied'),
      ),
    );
  });

  it('allows owner to remove a non-owner member snapshot', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1'),
        challengePayload({
          ownerId: 'owner',
          memberIds: ['owner', 'member-1'],
        }),
      );
      await setDoc(
        doc(context.firestore(), 'challenges/ch_1/members/member-1'),
        memberPayload('member-1'),
      );
    });

    const ownerDb = testEnv.authenticatedContext('owner').firestore();
    const batch = writeBatch(ownerDb);
    batch.update(doc(ownerDb, 'challenges/ch_1'), {memberIds: ['owner']});
    batch.delete(doc(ownerDb, 'challenges/ch_1/members/member-1'));
    await assertSucceeds(batch.commit());
  });
});
