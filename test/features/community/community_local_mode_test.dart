import 'package:life_app/models/community_challenge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/community/community_challenges_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/community_challenges_provider.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/services/engagement/engagement_store.dart';

void main() {
  testWidgets('local community explains availability without starting services',
      (tester) async {
    late AppLocalizations strings;
    await tester.runAsync(() async {
      strings = await AppLocalizations.load(const Locale('en'));
    });
    var reads = 0;
    Never unexpected() {
      reads++;
      throw StateError('Disabled community dependency');
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [
        onlineServicesPolicyProvider
            .overrideWithValue(const OnlineServicesPolicy()),
        communityChallengesProvider.overrideWith(_UnexpectedChallenges.new),
        engagementStoreProvider.overrideWith(_UnexpectedEngagement.new),
        firebaseAuthProvider.overrideWith((ref) => unexpected()),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          _LoadedStrings(strings),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const CommunityChallengesPage(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Online challenges are unavailable'),
        findsOneWidget);
    expect(find.byIcon(Icons.group_add_outlined), findsNothing);
    expect(reads, 0);
    expect(tester.takeException(), isNull);
  });
}

class _UnexpectedChallenges extends CommunityChallengesNotifier {
  @override
  Future<List<CommunityChallenge>> build() async =>
      throw StateError('Challenges must not be loaded');
}

class _UnexpectedEngagement extends EngagementStore {
  @override
  Future<UserEngagementState> build() async =>
      throw StateError('Engagement must not be loaded');
}

class _LoadedStrings extends LocalizationsDelegate<AppLocalizations> {
  const _LoadedStrings(this.strings);
  final AppLocalizations strings;
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(strings);
  @override
  bool shouldReload(covariant _LoadedStrings old) => false;
}
