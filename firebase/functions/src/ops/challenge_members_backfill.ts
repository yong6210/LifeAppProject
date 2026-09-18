import * as admin from 'firebase-admin';
import {syncChallengeMembersSubcollection} from '../index';

interface CliOptions {
  apply: boolean;
  limit: number;
  sampleSize: number;
  startAfterId: string | null;
  help: boolean;
}

interface BackfillSummary {
  scanned: number;
  withLegacyMembers: number;
  withoutLegacyMembers: number;
  withSubcollection: number;
  missingSubcollection: number;
  syncedChallenges: number;
  syncedMembers: number;
  removedMembers: number;
  memberIdsUpdated: number;
  syncSkipped: number;
  failedChallenges: number;
  failureSamples: string[];
  candidateSamples: string[];
}

function parsePositiveInt(raw: string, field: string): number {
  const parsed = Number(raw);
  if (!Number.isFinite(parsed) || parsed <= 0) {
    throw new Error(`Invalid ${field}: ${raw}`);
  }
  return Math.floor(parsed);
}

function parseCliOptions(args: string[]): CliOptions {
  const options: CliOptions = {
    apply: false,
    limit: 500,
    sampleSize: 20,
    startAfterId: null,
    help: false,
  };

  for (const arg of args) {
    if (arg === '--help' || arg === '-h') {
      options.help = true;
      continue;
    }
    if (arg === '--apply') {
      options.apply = true;
      continue;
    }
    if (arg === '--dry-run') {
      options.apply = false;
      continue;
    }
    if (arg.startsWith('--limit=')) {
      options.limit = parsePositiveInt(arg.slice('--limit='.length), 'limit');
      continue;
    }
    if (arg.startsWith('--sample-size=')) {
      options.sampleSize = parsePositiveInt(
        arg.slice('--sample-size='.length),
        'sample-size',
      );
      continue;
    }
    if (arg.startsWith('--start-after=')) {
      const value = arg.slice('--start-after='.length).trim();
      options.startAfterId = value || null;
      continue;
    }

    throw new Error(`Unknown argument: ${arg}`);
  }

  return options;
}

function printUsage(): void {
  const lines = [
    'Usage: node lib/ops/challenge_members_backfill.js [options]',
    '',
    'Options:',
    '  --dry-run              Scan only (default)',
    '  --apply                Execute sync mutations',
    '  --limit=<number>       Number of challenges to scan (default: 500)',
    '  --sample-size=<number> Max sample ids in output (default: 20)',
    '  --start-after=<id>     Continue pagination after challenge id',
    '  --help, -h             Show this help',
  ];
  console.log(lines.join('\n'));
}

function asLegacyMembers(raw: unknown): unknown[] {
  return Array.isArray(raw) ? raw : [];
}

async function hasSubcollectionMembers(
  challengeRef: FirebaseFirestore.DocumentReference,
): Promise<boolean> {
  const snapshot = await challengeRef.collection('members').limit(1).get();
  return !snapshot.empty;
}

function pushSample(samples: string[], value: string, sampleSize: number): void {
  if (samples.length >= sampleSize) {
    return;
  }
  samples.push(value);
}

async function main(): Promise<void> {
  const options = parseCliOptions(process.argv.slice(2));
  if (options.help) {
    printUsage();
    return;
  }

  if (!admin.apps.length) {
    admin.initializeApp();
  }

  const firestore = admin.firestore();
  let query = firestore
    .collection('challenges')
    .orderBy(admin.firestore.FieldPath.documentId())
    .limit(options.limit);

  if (options.startAfterId) {
    query = query.startAfter(options.startAfterId);
  }

  const challengeSnap = await query.get();
  const summary: BackfillSummary = {
    scanned: 0,
    withLegacyMembers: 0,
    withoutLegacyMembers: 0,
    withSubcollection: 0,
    missingSubcollection: 0,
    syncedChallenges: 0,
    syncedMembers: 0,
    removedMembers: 0,
    memberIdsUpdated: 0,
    syncSkipped: 0,
    failedChallenges: 0,
    failureSamples: [],
    candidateSamples: [],
  };

  for (const challengeDoc of challengeSnap.docs) {
    summary.scanned += 1;
    const data = challengeDoc.data();
    const legacyMembers = asLegacyMembers(data.members);
    if (legacyMembers.length === 0) {
      summary.withoutLegacyMembers += 1;
      continue;
    }

    summary.withLegacyMembers += 1;
    const hasSubMembers = await hasSubcollectionMembers(challengeDoc.ref);
    if (hasSubMembers) {
      summary.withSubcollection += 1;
    } else {
      summary.missingSubcollection += 1;
      pushSample(summary.candidateSamples, challengeDoc.id, options.sampleSize);
    }

    if (!options.apply) {
      continue;
    }

    try {
      const result = await syncChallengeMembersSubcollection({
        challengeRef: challengeDoc.ref,
        challengeData: data,
        serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
      });

      if (result.skipped) {
        summary.syncSkipped += 1;
        continue;
      }

      summary.syncedChallenges += 1;
      summary.syncedMembers += result.syncedMembers;
      summary.removedMembers += result.removedMembers;
      if (result.memberIdsUpdated) {
        summary.memberIdsUpdated += 1;
      }
    } catch (error) {
      summary.failedChallenges += 1;
      const message = error instanceof Error ? error.message : String(error);
      const sample = `${challengeDoc.id}: ${message}`;
      pushSample(summary.failureSamples, sample, options.sampleSize);
    }
  }

  const output = {
    mode: options.apply ? 'apply' : 'dry-run',
    scannedCount: challengeSnap.size,
    nextCursor: challengeSnap.docs.length
      ? challengeSnap.docs[challengeSnap.docs.length - 1].id
      : null,
    summary,
    generatedAt: new Date().toISOString(),
  };

  console.log(JSON.stringify(output, null, 2));

  if (summary.failedChallenges > 0) {
    process.exitCode = 2;
  }
}

if (require.main === module) {
  void main().catch((error) => {
    console.error('challenge_members_backfill failed', error);
    process.exitCode = 1;
  });
}
