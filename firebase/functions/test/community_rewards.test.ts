import * as admin from 'firebase-admin';
import * as functionsTest from 'firebase-functions-test';
import {
  communityClaimDailyQuest,
  communityGetRewardState,
  communityRedeemReward,
} from '../src/index';

const fft = functionsTest({
  projectId: 'demo-test',
  databaseURL: 'https://demo-test.firebaseio.com',
});

jest.mock('firebase-admin', () => {
  class MockTimestamp {
    private readonly value: Date;

    constructor(value: Date) {
      this.value = value;
    }

    toDate(): Date {
      return this.value;
    }

    static fromDate(value: Date): MockTimestamp {
      return new MockTimestamp(value);
    }
  }

  const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value));

  const isObject = (value: unknown): value is Record<string, unknown> =>
    Boolean(value) && typeof value === 'object' && !Array.isArray(value);

  const mergeDeep = (
    base: Record<string, unknown>,
    patch: Record<string, unknown>,
  ): Record<string, unknown> => {
    const result: Record<string, unknown> = {...base};
    for (const [key, value] of Object.entries(patch)) {
      const current = result[key];
      if (isObject(current) && isObject(value)) {
        result[key] = mergeDeep(current, value);
      } else {
        result[key] = value;
      }
    }
    return result;
  };

  const store = new Map<string, Record<string, unknown>>();
  let autoId = 0;

  const getPathData = (path: string): Record<string, unknown> | undefined => {
    const data = store.get(path);
    return data ? clone(data) : undefined;
  };

  const writePathData = (
    path: string,
    value: Record<string, unknown>,
    options?: {merge?: boolean},
  ): void => {
    const incoming = clone(value);
    if (!options?.merge) {
      store.set(path, incoming);
      return;
    }

    const previous = store.get(path);
    if (!previous) {
      store.set(path, incoming);
      return;
    }

    store.set(path, mergeDeep(previous, incoming));
  };

  const createDocRef = (path: string) => ({
    path,
    get: jest.fn(async () => {
      const data = getPathData(path);
      return {
        exists: data !== undefined,
        data: () => data,
      };
    }),
    set: jest.fn(async (value: Record<string, unknown>, options?: {merge?: boolean}) => {
      writePathData(path, value, options);
    }),
  });

  const createCollectionRef = (path: string) => ({
    doc: jest.fn((docId?: string) => {
      const resolvedId = docId ?? `auto-${++autoId}`;
      return createDocRef(`${path}/${resolvedId}`);
    }),
  });

  const runTransactionMock = jest.fn(async (fn: (tx: any) => Promise<any>) => {
    const tx = {
      get: jest.fn(async (ref: {get: () => Promise<unknown>}) => ref.get()),
      set: jest.fn((
        ref: {path: string},
        value: Record<string, unknown>,
        options?: {merge?: boolean},
      ) => {
        writePathData(ref.path, value, options);
      }),
    };
    return fn(tx);
  });

  const firestoreInstance: any = {
    doc: jest.fn((path: string) => createDocRef(path)),
    collection: jest.fn((path: string) => createCollectionRef(path)),
    runTransaction: runTransactionMock,
  };

  const firestoreFn: any = jest.fn(() => firestoreInstance);
  firestoreFn.FieldValue = {
    serverTimestamp: jest.fn(() => '__server_timestamp__'),
  };
  firestoreFn.Timestamp = MockTimestamp;

  return {
    apps: [],
    initializeApp: jest.fn(),
    firestore: firestoreFn,
    credential: {applicationDefault: jest.fn()},
    FieldValue: {
      serverTimestamp: jest.fn(() => '__server_timestamp__'),
    },
    __mock: {
      reset: () => {
        store.clear();
        autoId = 0;
        runTransactionMock.mockClear();
        firestoreInstance.doc.mockClear();
        firestoreInstance.collection.mockClear();
      },
      setDoc: (path: string, value: Record<string, unknown>) => {
        store.set(path, clone(value));
      },
      getDoc: (path: string) => getPathData(path),
    },
  };
});

const toUtcDateKey = (value: Date): number =>
  value.getUTCFullYear() * 10000 + (value.getUTCMonth() + 1) * 100 + value.getUTCDate();

describe('communityGetRewardState', () => {
  const wrapped = fft.wrap(communityGetRewardState);

  afterEach(() => {
    const adminAny = admin as any;
    adminAny.__mock.reset();
  });

  it('returns default state for a new user', async () => {
    const result = await wrapped({}, {auth: {uid: 'user-1'}} as any);

    expect(result.ok).toBe(true);
    expect(result.initialized).toBe(false);
    expect(result.state.coins).toBe(0);
    expect(result.state.dailyQuestCompleted).toBe(false);
  });
});

describe('communityClaimDailyQuest', () => {
  const wrapped = fft.wrap(communityClaimDailyQuest);

  afterEach(() => {
    const adminAny = admin as any;
    adminAny.__mock.reset();
  });

  it('awards +15 coins and stores daily completion', async () => {
    const uid = 'claim-user';
    const result = await wrapped(
      {idempotencyKey: 'claim_daily_0001'},
      {auth: {uid}} as any,
    );

    expect(result.ok).toBe(true);
    expect(result.reward.coinsGranted).toBe(15);
    expect(result.reward.passGranted).toBe(0);
    expect(result.state.coins).toBe(15);
    expect(result.state.dailyQuestCompleted).toBe(true);
  });

  it('returns the cached result when idempotency key is replayed', async () => {
    const uid = 'claim-idempotent-user';
    const first = await wrapped(
      {idempotencyKey: 'claim_daily_0002'},
      {auth: {uid}} as any,
    );
    const second = await wrapped(
      {idempotencyKey: 'claim_daily_0002'},
      {auth: {uid}} as any,
    );

    expect(second).toEqual(first);
  });

  it('rejects a second daily claim with a different idempotency key on the same day', async () => {
    const uid = 'claim-duplicate-user';
    await wrapped({idempotencyKey: 'claim_daily_0003'}, {auth: {uid}} as any);

    await expect(
      wrapped({idempotencyKey: 'claim_daily_0004'}, {auth: {uid}} as any),
    ).rejects.toMatchObject({code: 'failed-precondition'});
  });

  it('grants one pass every 45 completed days', async () => {
    const uid = 'claim-pass-user';
    const adminAny = admin as any;
    const todayKey = toUtcDateKey(new Date());
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 10,
      streakDays: 44,
      totalCompletedDays: 44,
      routineBoostPasses: 0,
      routineBoostActiveUntil: null,
      musicUnlocked: false,
      lastQuestDateKey: todayKey - 1,
    });

    const result = await wrapped(
      {idempotencyKey: 'claim_daily_0045'},
      {auth: {uid}} as any,
    );

    expect(result.reward.passGranted).toBe(1);
    expect(result.state.routineBoostPasses).toBe(1);
    expect(result.state.totalCompletedDays).toBe(45);
  });
});

describe('communityRedeemReward', () => {
  const wrapped = fft.wrap(communityRedeemReward);

  afterEach(() => {
    const adminAny = admin as any;
    adminAny.__mock.reset();
  });

  it('spends 200 coins to unlock the music pack', async () => {
    const uid = 'redeem-music-user';
    const adminAny = admin as any;
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 250,
      streakDays: 0,
      totalCompletedDays: 0,
      routineBoostPasses: 0,
      routineBoostActiveUntil: null,
      musicUnlocked: false,
      lastQuestDateKey: 0,
    });

    const result = await wrapped(
      {idempotencyKey: 'redeem_music_0001', rewardId: 'music_pack'},
      {auth: {uid}} as any,
    );

    expect(result.ok).toBe(true);
    expect(result.applied.rewardId).toBe('music_pack');
    expect(result.applied.coinsSpent).toBe(200);
    expect(result.state.coins).toBe(50);
    expect(result.state.musicUnlocked).toBe(true);
  });

  it('rejects music pack re-unlock requests', async () => {
    const uid = 'redeem-music-repeat-user';
    const adminAny = admin as any;
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 1000,
      streakDays: 0,
      totalCompletedDays: 0,
      routineBoostPasses: 0,
      routineBoostActiveUntil: null,
      musicUnlocked: true,
      lastQuestDateKey: 0,
    });

    await expect(
      wrapped(
        {idempotencyKey: 'redeem_music_0002', rewardId: 'music_pack'},
        {auth: {uid}} as any,
      ),
    ).rejects.toMatchObject({code: 'failed-precondition'});
  });

  it('consumes one pass and activates a 7-day routine boost', async () => {
    const uid = 'redeem-pass-user';
    const adminAny = admin as any;
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 0,
      streakDays: 0,
      totalCompletedDays: 0,
      routineBoostPasses: 2,
      routineBoostActiveUntil: null,
      musicUnlocked: false,
      lastQuestDateKey: 0,
    });

    const result = await wrapped(
      {idempotencyKey: 'redeem_boost_0001', rewardId: 'routine_boost_7d'},
      {auth: {uid}} as any,
    );

    expect(result.ok).toBe(true);
    expect(result.applied.rewardId).toBe('routine_boost_7d');
    expect(result.applied.passesSpent).toBe(1);
    expect(result.applied.routineBoostActiveUntil).not.toBeNull();
    expect(result.state.routineBoostPasses).toBe(1);
  });

  it('returns cached redeem result when idempotency key is replayed', async () => {
    const uid = 'redeem-idempotent-user';
    const adminAny = admin as any;
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 260,
      streakDays: 0,
      totalCompletedDays: 0,
      routineBoostPasses: 0,
      routineBoostActiveUntil: null,
      musicUnlocked: false,
      lastQuestDateKey: 0,
    });

    const first = await wrapped(
      {idempotencyKey: 'redeem_music_cached_0001', rewardId: 'music_pack'},
      {auth: {uid}} as any,
    );
    const second = await wrapped(
      {idempotencyKey: 'redeem_music_cached_0001', rewardId: 'music_pack'},
      {auth: {uid}} as any,
    );

    expect(second).toEqual(first);
  });

  it('rejects idempotency key reuse with a different reward payload', async () => {
    const uid = 'redeem-idempotent-mismatch-user';
    const adminAny = admin as any;
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 500,
      streakDays: 0,
      totalCompletedDays: 0,
      routineBoostPasses: 1,
      routineBoostActiveUntil: null,
      musicUnlocked: false,
      lastQuestDateKey: 0,
    });

    await wrapped(
      {idempotencyKey: 'redeem_key_conflict_0001', rewardId: 'music_pack'},
      {auth: {uid}} as any,
    );

    await expect(
      wrapped(
        {
          idempotencyKey: 'redeem_key_conflict_0001',
          rewardId: 'routine_boost_7d',
        },
        {auth: {uid}} as any,
      ),
    ).rejects.toMatchObject({code: 'failed-precondition'});
  });

  it('extends routine boost from current active-until baseline', async () => {
    const uid = 'redeem-pass-extend-user';
    const adminAny = admin as any;
    const existingUntil = new Date(Date.now() + 3 * 24 * 60 * 60 * 1000);
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 0,
      streakDays: 0,
      totalCompletedDays: 0,
      routineBoostPasses: 3,
      routineBoostActiveUntil: existingUntil.toISOString(),
      musicUnlocked: false,
      lastQuestDateKey: 0,
    });

    const result = await wrapped(
      {idempotencyKey: 'redeem_boost_extend_0001', rewardId: 'routine_boost_7d'},
      {auth: {uid}} as any,
    );

    const appliedUntilIso = result.applied.routineBoostActiveUntil;
    expect(appliedUntilIso).not.toBeNull();
    const appliedUntil = new Date(appliedUntilIso);
    expect(appliedUntil.getTime()).toBeGreaterThan(existingUntil.getTime());
    expect(appliedUntil.getTime() - existingUntil.getTime()).toBeGreaterThanOrEqual(
      6 * 24 * 60 * 60 * 1000,
    );
  });

  it('rejects reusing a claim idempotency key for redeem operation', async () => {
    const uid = 'redeem-cross-operation-user';
    const claimWrapped = fft.wrap(communityClaimDailyQuest);
    const adminAny = admin as any;
    adminAny.__mock.setDoc(`users/${uid}/community_rewards/state`, {
      coins: 300,
      streakDays: 0,
      totalCompletedDays: 0,
      routineBoostPasses: 1,
      routineBoostActiveUntil: null,
      musicUnlocked: false,
      lastQuestDateKey: 0,
    });

    await claimWrapped(
      {idempotencyKey: 'cross_operation_key_0001'},
      {auth: {uid}} as any,
    );

    await expect(
      wrapped(
        {idempotencyKey: 'cross_operation_key_0001', rewardId: 'music_pack'},
        {auth: {uid}} as any,
      ),
    ).rejects.toMatchObject({code: 'failed-precondition'});
  });

  it('rejects invalid idempotency keys', async () => {
    await expect(
      wrapped(
        {idempotencyKey: 'short', rewardId: 'music_pack'},
        {auth: {uid: 'bad-idempotency'}} as any,
      ),
    ).rejects.toMatchObject({code: 'invalid-argument'});
  });
});
