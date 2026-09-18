"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
const admin = require("firebase-admin");
const fs = require("fs");
const path = require("path");
function parsePositiveInt(raw, field) {
    const parsed = Number(raw);
    if (!Number.isFinite(parsed) || parsed <= 0) {
        throw new Error(`Invalid ${field}: ${raw}`);
    }
    return Math.floor(parsed);
}
function parseCliOptions(args) {
    const options = {
        limit: 500,
        sampleSize: 20,
        startAfterId: null,
        markdownPath: null,
        help: false,
    };
    for (const arg of args) {
        if (arg === '--help' || arg === '-h') {
            options.help = true;
            continue;
        }
        if (arg.startsWith('--limit=')) {
            options.limit = parsePositiveInt(arg.slice('--limit='.length), 'limit');
            continue;
        }
        if (arg.startsWith('--sample-size=')) {
            options.sampleSize = parsePositiveInt(arg.slice('--sample-size='.length), 'sample-size');
            continue;
        }
        if (arg.startsWith('--start-after=')) {
            const value = arg.slice('--start-after='.length).trim();
            options.startAfterId = value || null;
            continue;
        }
        if (arg.startsWith('--markdown=')) {
            const value = arg.slice('--markdown='.length).trim();
            options.markdownPath = value || null;
            continue;
        }
        throw new Error(`Unknown argument: ${arg}`);
    }
    return options;
}
function printUsage() {
    const lines = [
        'Usage: node lib/ops/challenge_members_monitor.js [options]',
        '',
        'Options:',
        '  --limit=<number>       Number of challenges to scan (default: 500)',
        '  --sample-size=<number> Max sample ids in output (default: 20)',
        '  --start-after=<id>     Continue pagination after challenge id',
        '  --markdown=<path>      Write markdown report',
        '  --help, -h             Show this help',
    ];
    console.log(lines.join('\n'));
}
function asMembers(raw) {
    return Array.isArray(raw) ? raw : [];
}
function asMemberIds(raw) {
    if (!Array.isArray(raw)) {
        return [];
    }
    const seen = new Set();
    const values = [];
    for (const entry of raw) {
        if (typeof entry !== 'string') {
            continue;
        }
        const id = entry.trim();
        if (!id || seen.has(id)) {
            continue;
        }
        seen.add(id);
        values.push(id);
    }
    return values;
}
async function hasSubcollectionMembers(challengeRef) {
    const snapshot = await challengeRef.collection('members').limit(1).get();
    return !snapshot.empty;
}
function pushSample(samples, value, sampleSize) {
    if (samples.length >= sampleSize) {
        return;
    }
    samples.push(value);
}
function writeMarkdownReport(filePath, output) {
    const summary = output.summary;
    const nextCursor = output.nextCursor;
    const generatedAt = output.generatedAt;
    const lines = [
        '# Challenge Members Monitoring Report',
        '',
        `- Generated At: ${generatedAt}`,
        `- Scanned: ${summary.scanned}`,
        `- Next Cursor: ${nextCursor ?? 'null'}`,
        '',
        '## Metrics',
        '',
        '| Metric | Value |',
        '| --- | ---: |',
        `| withLegacyMembers | ${summary.withLegacyMembers} |`,
        `| withSubcollectionMembers | ${summary.withSubcollectionMembers} |`,
        `| legacyOnly | ${summary.legacyOnly} |`,
        `| memberIdsOnly | ${summary.memberIdsOnly} |`,
        `| subcollectionOnly | ${summary.subcollectionOnly} |`,
        `| noMemberSource | ${summary.noMemberSource} |`,
        `| memberIdsMissing | ${summary.memberIdsMissing} |`,
        `| memberIdsWithoutSubcollection | ${summary.memberIdsWithoutSubcollection} |`,
        '',
        '## Sample IDs',
        '',
        `- legacyOnly: ${summary.legacyOnlySamples.join(', ') || '(none)'}`,
        '- memberIdsMissing: '
            + `${summary.memberIdsMissingSamples.join(', ') || '(none)'}`,
        '- memberIdsWithoutSubcollection: '
            + `${summary.memberIdsWithoutSubcollectionSamples.join(', ') || '(none)'}`,
        '',
    ];
    const resolvedPath = path.resolve(filePath);
    fs.mkdirSync(path.dirname(resolvedPath), { recursive: true });
    fs.writeFileSync(resolvedPath, lines.join('\n'), 'utf8');
}
async function main() {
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
    const summary = {
        scanned: 0,
        withLegacyMembers: 0,
        withSubcollectionMembers: 0,
        legacyOnly: 0,
        memberIdsOnly: 0,
        subcollectionOnly: 0,
        noMemberSource: 0,
        memberIdsMissing: 0,
        memberIdsWithoutSubcollection: 0,
        legacyOnlySamples: [],
        memberIdsMissingSamples: [],
        memberIdsWithoutSubcollectionSamples: [],
    };
    for (const challengeDoc of challengeSnap.docs) {
        summary.scanned += 1;
        const data = challengeDoc.data();
        const legacyMembers = asMembers(data.members);
        const memberIds = asMemberIds(data.memberIds);
        const hasSubMembers = await hasSubcollectionMembers(challengeDoc.ref);
        const hasLegacyMembers = legacyMembers.length > 0;
        const hasMemberIds = memberIds.length > 0;
        if (hasLegacyMembers) {
            summary.withLegacyMembers += 1;
        }
        if (hasSubMembers) {
            summary.withSubcollectionMembers += 1;
        }
        if (hasLegacyMembers && !hasSubMembers) {
            summary.legacyOnly += 1;
            pushSample(summary.legacyOnlySamples, challengeDoc.id, options.sampleSize);
        }
        if (!hasLegacyMembers && hasMemberIds && !hasSubMembers) {
            summary.memberIdsOnly += 1;
        }
        if (!hasLegacyMembers && !hasMemberIds && hasSubMembers) {
            summary.subcollectionOnly += 1;
        }
        if (!hasLegacyMembers && !hasMemberIds && !hasSubMembers) {
            summary.noMemberSource += 1;
        }
        if (hasSubMembers && !hasMemberIds) {
            summary.memberIdsMissing += 1;
            pushSample(summary.memberIdsMissingSamples, challengeDoc.id, options.sampleSize);
        }
        if (hasMemberIds && !hasSubMembers) {
            summary.memberIdsWithoutSubcollection += 1;
            pushSample(summary.memberIdsWithoutSubcollectionSamples, challengeDoc.id, options.sampleSize);
        }
    }
    const output = {
        scannedCount: challengeSnap.size,
        nextCursor: challengeSnap.docs.length
            ? challengeSnap.docs[challengeSnap.docs.length - 1].id
            : null,
        summary,
        generatedAt: new Date().toISOString(),
    };
    if (options.markdownPath) {
        writeMarkdownReport(options.markdownPath, output);
    }
    console.log(JSON.stringify(output, null, 2));
}
if (require.main === module) {
    void main().catch((error) => {
        console.error('challenge_members_monitor failed', error);
        process.exitCode = 1;
    });
}
//# sourceMappingURL=challenge_members_monitor.js.map