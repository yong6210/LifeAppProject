import {readFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {
  RulesTestEnvironment,
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {doc, getDoc, setDoc} from 'firebase/firestore';

const projectId = 'demo-life-app-rules';

describe('firestore community reward rules', () => {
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

  it('allows owner read for /users/{uid}/community_rewards/*', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'users/alice/community_rewards/state'),
        {coins: 10},
      );
    });

    const aliceDb = testEnv.authenticatedContext('alice').firestore();
    await assertSucceeds(
      getDoc(doc(aliceDb, 'users/alice/community_rewards/state')),
    );
  });

  it('denies owner write for /users/{uid}/community_rewards/*', async () => {
    const aliceDb = testEnv.authenticatedContext('alice').firestore();
    await assertFails(
      setDoc(doc(aliceDb, 'users/alice/community_rewards/state'), {coins: 999}),
    );
  });

  it('denies cross-user read for /users/{uid}/community_rewards/*', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'users/alice/community_rewards/state'),
        {coins: 22},
      );
    });

    const bobDb = testEnv.authenticatedContext('bob').firestore();
    await assertFails(
      getDoc(doc(bobDb, 'users/alice/community_rewards/state')),
    );
  });

  it('keeps existing non-reward path write permissions for daily summaries', async () => {
    const aliceDb = testEnv.authenticatedContext('alice').firestore();
    await assertSucceeds(
      setDoc(
        doc(aliceDb, 'users/alice/daily_summaries/20260304'),
        {mood: 'steady'},
      ),
    );
  });

  it('denies owner read for /users/{uid}/community_rewards/operations/*', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(
          context.firestore(),
          'users/alice/community_rewards/state/operations/op_001',
        ),
        {requestHash: 'communityRedeemReward:v1:music_pack'},
      );
    });

    const aliceDb = testEnv.authenticatedContext('alice').firestore();
    await assertFails(
      getDoc(
        doc(
          aliceDb,
          'users/alice/community_rewards/state/operations/op_001',
        ),
      ),
    );
  });

  it('allows owner read for /users/{uid}/community_rewards/events/*', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(
          context.firestore(),
          'users/alice/community_rewards/state/events/event_1',
        ),
        {type: 'quest_claimed'},
      );
    });

    const aliceDb = testEnv.authenticatedContext('alice').firestore();
    await assertSucceeds(
      getDoc(
        doc(aliceDb, 'users/alice/community_rewards/state/events/event_1'),
      ),
    );
  });
});
