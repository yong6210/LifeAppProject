import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/providers/feature_flags.dart';
import 'package:life_app/widgets/community_buddy_gate.dart';

void main() {
  test('community and Life Buddy are hidden by default', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(communityAndBuddyEnabledProvider), isFalse);
  });

  Future<void> pumpGate(WidgetTester tester, {required bool enabled}) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          communityAndBuddyEnabledProvider.overrideWithValue(enabled),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: CommunityBuddyGate(child: Text('CHALLENGES')),
        ),
      ),
    );
  }

  testWidgets('the gate hides its child while the flag is off', (tester) async {
    await pumpGate(tester, enabled: false);
    expect(find.text('CHALLENGES'), findsNothing);
  });

  testWidgets('turning the flag on shows the child again', (tester) async {
    await pumpGate(tester, enabled: true);
    expect(find.text('CHALLENGES'), findsOneWidget);
  });
}
