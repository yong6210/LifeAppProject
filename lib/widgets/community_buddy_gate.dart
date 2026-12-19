import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/providers/feature_flags.dart';

/// Shows [child] only while community challenges and Life Buddy are turned
/// on (see [communityAndBuddyEnabledProvider]); otherwise takes no space.
class CommunityBuddyGate extends ConsumerWidget {
  const CommunityBuddyGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(communityAndBuddyEnabledProvider)) {
      return const SizedBox.shrink();
    }
    return child;
  }
}
