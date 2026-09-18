import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/features/life_buddy/life_buddy_quest_ui.dart';
import 'package:life_app/features/life_buddy/life_buddy_page.dart';
import 'package:life_app/features/life_buddy/life_buddy_state_controller.dart';
import 'package:life_app/features/life_buddy/life_buddy_service.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/life_buddy_providers.dart';
import 'package:life_app/services/life_buddy/life_buddy_remote_service.dart';
import 'package:life_app/services/life_buddy/life_buddy_quest_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/providers/online_services_policy.dart';

class _FakeLifeBuddyController extends LifeBuddyStateController {
  _FakeLifeBuddyController(this._state);

  final LifeBuddyState _state;

  @override
  Future<LifeBuddyState> build() async => _state;
}

class _FakeRemoteService extends LifeBuddyRemoteService {
  bool called = false;
  String? lastQuestId;

  @override
  Future<ClaimQuestResult> claimDailyQuest(String questId) async {
    called = true;
    lastQuestId = questId;
    return ClaimQuestResult(ok: true, questId: questId, coinsRewarded: 20);
  }
}

class _FakeQuestStore extends LifeBuddyQuestStore {
  bool claimed = false;
  String? markedQuestId;

  _FakeQuestStore() : super();

  @override
  Future<bool> hasClaimedToday(
    DateTime now, {
    String questId = LifeBuddyQuestStore.defaultQuestId,
  }) async =>
      claimed;

  @override
  Future<void> markClaimed(
    DateTime now, {
    String questId = LifeBuddyQuestStore.defaultQuestId,
  }) async {
    claimed = true;
    markedQuestId = questId;
  }

  @override
  Future<void> clear({String? questId}) async {
    claimed = false;
    markedQuestId = null;
  }
}

class _FakeInventoryController extends LifeBuddyInventoryController {
  _FakeInventoryController(this._inventory);

  final LifeBuddyInventory _inventory;

  @override
  Future<LifeBuddyInventory> build() async => _inventory;
}

class _TestAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _TestAppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture(
      AppLocalizations.testing(locale: locale, translations: const {
        'lifebuddy_level_badge': 'Lv. {level}',
        'lifebuddy_buff_focus_label': 'Focus XP +{percent}%',
        'lifebuddy_buff_sleep_label': 'Sleep bonus +{percent}%',
      }),
    );
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

Widget _buildTestApp(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      _TestAppLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const sampleState = LifeBuddyState(
    level: 5,
    experience: 40,
    mood: LifeBuddyMood.radiant,
    room: RoomLoadout(equipped: {DecorSlot.bed: 'bed_basic'}),
  );

  final sampleBuffs = {
    LifeBuffType.focusXpMultiplier: 0.1,
    LifeBuffType.sleepQualityBonus: 0.05,
  };

  const premiumStatus = PremiumStatus(
    isPremium: true,
    usesCachedValue: false,
    hasCachedValue: true,
    isLoading: false,
    revenueCatAvailable: true,
    isInGracePeriod: false,
    gracePeriodEndsAt: null,
    expirationDate: null,
    isExpired: false,
  );

  const sampleInventory = LifeBuddyInventory(
    ownedDecorIds: {'bed_basic', 'desk_focus'},
    coins: 250,
    isPremiumUser: true,
  );

  testWidgets('local character keeps saved progress without remote rewards',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(2000, 3000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = _FakeLifeBuddyController(sampleState);
    var remoteReads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        onlineServicesPolicyProvider
            .overrideWithValue(const OnlineServicesPolicy()),
        lifeBuddyStateProvider.overrideWith(() => controller),
        premiumStatusProvider.overrideWithValue(premiumStatus),
        lifeBuddyRemoteServiceProvider.overrideWith((ref) {
          remoteReads++;
          throw StateError('Remote service must not be constructed');
        }),
        lifeBuddyQuestStoreProvider.overrideWith((ref) {
          remoteReads++;
          throw StateError('Reward status must not be read');
        }),
      ],
      child: _buildTestApp(const LifeBuddyPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Lv. 5'), findsOneWidget);
    expect(find.text('lifebuddy_local_description'), findsOneWidget);
    expect(find.byType(QuestClaimButton), findsNothing);
    expect(find.text('lifebuddy_coins_title'), findsNothing);
    expect(controller.state.requireValue, same(sampleState));
    expect(remoteReads, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LifeBuddyPage renders mood, level, and buffs', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(2000, 3000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final remoteService = _FakeRemoteService();
    final questStore = _FakeQuestStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onlineServicesPolicyProvider.overrideWithValue(
            const OnlineServicesPolicy(accounts: true, buddyRewards: true),
          ),
          lifeBuddyStateProvider.overrideWith(
            () => _FakeLifeBuddyController(sampleState),
          ),
          lifeBuddyBuffsProvider.overrideWithValue(sampleBuffs),
          lifeBuddyServiceProvider.overrideWithValue(LifeBuddyService()),
          premiumStatusProvider.overrideWithValue(premiumStatus),
          lifeBuddyRemoteServiceProvider.overrideWithValue(remoteService),
          lifeBuddyQuestClaimingProvider.overrideWithValue(
            ValueNotifier(false),
          ),
          lifeBuddyQuestStoreProvider.overrideWithValue(questStore),
          lifeBuddyQuestStatusProvider.overrideWith(
            (ref) async => !questStore.claimed,
          ),
          lifeBuddyInventoryProvider.overrideWith(
            () => _FakeInventoryController(sampleInventory),
          ),
        ],
        child: _buildTestApp(const LifeBuddyPage()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('🤩'), findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome), findsOneWidget);
    expect(find.byType(QuestClaimButton), findsOneWidget);
    expect(find.text('Lv. 5'), findsOneWidget);
    expect(find.text('Focus XP +10%'), findsOneWidget);
    expect(find.text('Sleep bonus +5%'), findsOneWidget);

    final questButton = find.descendant(
      of: find.byType(QuestClaimButton),
      matching: find.byType(FilledButton),
    );
    await tester.ensureVisible(questButton);
    final buttonWidget = tester.widget<FilledButton>(questButton);
    buttonWidget.onPressed?.call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(remoteService.called, isTrue);
    expect(remoteService.lastQuestId, LifeBuddyQuestStore.defaultQuestId);
    expect(questStore.claimed, isTrue);
    expect(questStore.markedQuestId, LifeBuddyQuestStore.defaultQuestId);
  });

  testWidgets('Quest claim button disables when already claimed', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(2000, 3000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final questStore = _FakeQuestStore()..claimed = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onlineServicesPolicyProvider.overrideWithValue(
            const OnlineServicesPolicy(accounts: true, buddyRewards: true),
          ),
          lifeBuddyStateProvider.overrideWith(
            () => _FakeLifeBuddyController(sampleState),
          ),
          lifeBuddyBuffsProvider.overrideWithValue(sampleBuffs),
          lifeBuddyServiceProvider.overrideWithValue(LifeBuddyService()),
          premiumStatusProvider.overrideWithValue(premiumStatus),
          lifeBuddyRemoteServiceProvider.overrideWithValue(
            _FakeRemoteService(),
          ),
          lifeBuddyQuestClaimingProvider.overrideWithValue(
            ValueNotifier(false),
          ),
          lifeBuddyQuestStoreProvider.overrideWithValue(questStore),
          lifeBuddyQuestStatusProvider.overrideWith((ref) async => false),
          lifeBuddyInventoryProvider.overrideWith(
            () => _FakeInventoryController(sampleInventory),
          ),
        ],
        child: _buildTestApp(const LifeBuddyPage()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(QuestClaimButton), findsOneWidget);
    final questButton = find.byType(QuestClaimButton).first;
    final questButtonWidget = tester.widget<QuestClaimButton>(questButton);
    expect(questButtonWidget.canClaim, isFalse);

    final filledButton = find.descendant(
      of: questButton,
      matching: find.byType(FilledButton),
    );
    final buttonWidget = tester.widget<FilledButton>(filledButton);
    expect(buttonWidget.onPressed, isNull);
  });
}
