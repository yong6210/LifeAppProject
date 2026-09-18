import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/stats_providers.dart';
import 'package:life_app/utils/date_range.dart';
import 'package:life_app/widgets/modern_animations.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'stats_page_sections.dart';

class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surfaceContainerLowest,
        appBar: AppBar(
          title: Text(
            context.l10n.tr('stats_appbar_title'),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          backgroundColor: theme.colorScheme.surfaceContainerLowest,
          elevation: 0,
          bottom: TabBar(
            indicatorColor: theme.colorScheme.primary,
            indicatorWeight: 3,
            labelColor: theme.colorScheme.primary,
            unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
            labelStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            tabs: [
              Tab(text: context.l10n.tr('stats_tab_daily')),
              Tab(text: context.l10n.tr('stats_tab_weekly')),
              Tab(text: context.l10n.tr('stats_tab_monthly')),
            ],
          ),
        ),
        body: AppPageFrame(
          safeArea: false,
          child: TabBarView(
            children: [
              _StatsTab(
                bucket: StatsTrendBucket.daily,
                count: 7,
                totalsProvider: dailyTotalsProvider,
              ),
              _StatsTab(
                bucket: StatsTrendBucket.weekly,
                count: 5,
                totalsProvider: weeklyTotalsProvider,
              ),
              _StatsTab(
                bucket: StatsTrendBucket.monthly,
                count: 6,
                totalsProvider: monthlyTotalsProvider,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
