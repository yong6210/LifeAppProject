import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/core/firebase/firestore_paths.dart';
import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/db.dart';
import 'package:life_app/services/journal/journal_store.dart';
import 'package:life_app/services/schedule/schedule_store.dart';

class AccountDeletionResult {
  const AccountDeletionResult({
    required this.firebaseAccountDeleted,
    required this.requiresReauthentication,
  });

  final bool firebaseAccountDeleted;
  final bool requiresReauthentication;
}

class AccountDeletionService {
  AccountDeletionService({
    required this.auth,
    required this.firestore,
    required this.keyManager,
  });

  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final EncryptionKeyManager keyManager;

  Future<AccountDeletionResult> deleteAccount() async {
    final user = auth.currentUser;
    final uid = user?.uid;

    if (uid != null) {
      await _deleteRemoteData(uid);
    }

    await _wipeLocalData();

    bool firebaseDeleted = false;
    bool requiresReauth = false;

    if (user != null && !user.isAnonymous) {
      try {
        await user.delete();
        firebaseDeleted = true;
      } on FirebaseAuthException catch (error) {
        if (error.code == 'requires-recent-login') {
          requiresReauth = true;
        } else {
          rethrow;
        }
      }
    } else {
      firebaseDeleted = true;
    }

    await AnalyticsService.logEvent('account_delete', {
      'had_remote_data': uid != null,
      'firebase_deleted': firebaseDeleted,
      'requires_reauth': requiresReauth,
    });

    return AccountDeletionResult(
      firebaseAccountDeleted: firebaseDeleted,
      requiresReauthentication: requiresReauth,
    );
  }

  /// Firestore allows at most 500 writes per batch; stay below it.
  static const int _maxBatchWrites = 400;

  Future<void> _deleteRemoteData(String uid) async {
    final refs = <DocumentReference<Map<String, dynamic>>>[];

    final summariesRef = firestore.collection(
      '${FirestorePaths.userDoc(uid)}/daily_summaries',
    );
    try {
      final snapshots = await summariesRef.get();
      refs.addAll(snapshots.docs.map((doc) => doc.reference));
    } catch (error) {
      debugPrint('Failed to list daily summaries for deletion: $error');
    }

    // Settings live on the user document itself (see FirestorePaths), so one
    // delete covers both.
    refs.add(firestore.doc(FirestorePaths.userDoc(uid)));

    try {
      for (var i = 0; i < refs.length; i += _maxBatchWrites) {
        final batch = firestore.batch();
        final end = (i + _maxBatchWrites).clamp(0, refs.length);
        for (final ref in refs.sublist(i, end)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
    } catch (error, stack) {
      debugPrint('Remote account data deletion failed: $error');
      await AnalyticsService.recordError(
        error,
        stack,
        reason: 'remote_account_deletion_failed',
      );
    }
  }

  Future<void> _wipeLocalData() async {
    final isar = await DB.instance();
    await isar.writeTxn(() async {
      await isar.sessions.clear();
      await isar.routines.clear();
      await isar.dailySummaryLocals.clear();
      await isar.settings.clear();
      await isar.changeLogs.clear();
      await isar.lifeBuddyStateLocals.clear();
    });

    await keyManager.reset();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('timer_state_v2');

    // The journal and the Tasks tab are stored outside Isar.
    await JournalStore.clear();
    try {
      await ScheduleStore().clear();
    } catch (error) {
      debugPrint('Failed to delete schedule files: $error');
    }
  }
}
