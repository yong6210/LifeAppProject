import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/online_services_policy.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    this.email,
    this.avatarUrl,
    this.timezone,
    this.premiumTier = 'free',
  });

  final String uid;
  final String displayName;
  final String? email;
  final String? avatarUrl;
  final String? timezone;
  final String premiumTier;

  factory UserProfile.fromFirestore(DocumentSnapshot doc) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
    final displayName = _nonEmptyOrFallback(
      _asNullableString(data['displayName']),
      'Anonymous User',
    );
    return UserProfile(
      uid: doc.id,
      displayName: displayName,
      email: _asNullableString(data['email']),
      avatarUrl: _asNullableString(data['avatarUrl']),
      timezone: _asNullableString(data['timezone']),
      premiumTier: _normalizePremiumTier(
        data['premiumTier'],
        legacyIsPremium: data['isPremium'],
      ),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'displayName': displayName,
      'email': email,
      'avatarUrl': avatarUrl,
      'timezone': timezone,
      'premiumTier': premiumTier,
    };
  }
}

String? _asNullableString(dynamic value) {
  if (value is! String) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _nonEmptyOrFallback(String? value, String fallback) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? fallback : trimmed;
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

class ProfileRepository {
  ProfileRepository(this._firestore);

  final FirebaseFirestore _firestore;
  static const String _usersPath = 'users';

  Future<UserProfile?> getUserProfile(String uid) async {
    final doc = await _firestore.collection(_usersPath).doc(uid).get();
    if (doc.exists) {
      return UserProfile.fromFirestore(doc);
    }
    return null;
  }

  Future<void> createUserProfile(UserProfile profile) async {
    await _firestore
        .collection(_usersPath)
        .doc(profile.uid)
        .set(profile.toFirestore());
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  if (!ref.watch(onlineServicesPolicyProvider).accounts) {
    throw UnsupportedError('Online accounts are disabled in this build.');
  }
  return ProfileRepository(FirebaseFirestore.instance);
});

final userProfileProvider = FutureProvider<UserProfile?>((ref) {
  if (!ref.watch(onlineServicesPolicyProvider).accounts) return null;
  final user = ref.watch(authControllerProvider).value;
  if (user == null) {
    return null;
  }
  return ref.watch(profileRepositoryProvider).getUserProfile(user.uid);
});
