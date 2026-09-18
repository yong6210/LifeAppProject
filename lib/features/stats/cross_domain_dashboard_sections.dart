part of 'cross_domain_dashboard_page.dart';

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.range,
    required this.onRangeChanged,
    required this.analytics,
  });

  final CrossDomainRange range;
  final ValueChanged<CrossDomainRange> onRangeChanged;
  final CrossDomainAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    if (analytics.points.isEmpty) {
      return _EmptyState(range: range, onRangeChanged: onRangeChanged);
    }

    final dateFormat = DateFormat.yMMMd(l10n.locale.toLanguageTag());
    final lastUpdated = analytics.points.last.date;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _RangeSelector(range: range, onChanged: onRangeChanged),
        const SizedBox(height: 16),
        Text(
          l10n.tr('analytics_dashboard_last_updated', {
            'date': dateFormat.format(lastUpdated),
          }),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        _SummaryGrid(analytics: analytics),
        const SizedBox(height: 16),
        _CorrelationRow(analytics: analytics),
        const SizedBox(height: 16),
        _HighlightsRow(analytics: analytics),
        const SizedBox(height: 16),
        _MetricsChart(points: analytics.points),
        const SizedBox(height: 16),
        _LegendBar(),
        const SizedBox(height: 12),
        _DataTable(points: analytics.points),
      ],
    );
  }
}

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({required this.range, required this.onChanged});

  final CrossDomainRange range;
  final ValueChanged<CrossDomainRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('analytics_dashboard_range_label'),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<CrossDomainRange>(
          segments: [
            ButtonSegment(
              value: CrossDomainRange.last7Days,
              label: Text(l10n.tr('analytics_dashboard_range_7')),
            ),
            ButtonSegment(
              value: CrossDomainRange.last14Days,
              label: Text(l10n.tr('analytics_dashboard_range_14')),
            ),
            ButtonSegment(
              value: CrossDomainRange.last30Days,
              label: Text(l10n.tr('analytics_dashboard_range_30')),
            ),
          ],
          selected: <CrossDomainRange>{range},
          onSelectionChanged: (selection) {
            if (selection.isEmpty) return;
            onChanged(selection.first);
          },
        ),
      ],
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.analytics});

  final CrossDomainAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final averageMood = analytics.averageMoodScore != null
        ? NumberFormat.percentPattern(
            l10n.locale.toLanguageTag(),
          ).format(analytics.averageMoodScore)
        : '—';
    final sleepDebtHours = (analytics.totalSleepDebtMinutes / 60).clamp(
      0,
      double.infinity,
    );

    final cards = [
      _SummaryCard(
        label: l10n.tr('analytics_dashboard_avg_focus'),
        value: l10n.tr('analytics_dashboard_summary_minutes', {
          'minutes': analytics.averageFocusMinutes.toStringAsFixed(0),
        }),
      ),
      _SummaryCard(
        label: l10n.tr('analytics_dashboard_avg_sleep'),
        value: l10n.tr('analytics_dashboard_summary_minutes', {
          'minutes': analytics.averageSleepMinutes.toStringAsFixed(0),
        }),
      ),
      _SummaryCard(
        label: l10n.tr('analytics_dashboard_avg_mood'),
        value: averageMood,
      ),
      _SummaryCard(
        label: l10n.tr('analytics_dashboard_sleep_debt'),
        value: l10n.tr('analytics_dashboard_sleep_debt_hours', {
          'hours': sleepDebtHours.toStringAsFixed(1),
        }),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;
        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i != cards.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }

        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              cards[i],
              if (i != cards.length - 1) const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CorrelationRow extends StatelessWidget {
  const _CorrelationRow({required this.analytics});

  final CrossDomainAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cards = [
      _CorrelationCard(
        label: l10n.tr('analytics_dashboard_correlation_focus_sleep'),
        value: analytics.focusSleepCorrelation,
      ),
      _CorrelationCard(
        label: l10n.tr('analytics_dashboard_correlation_sleep_mood'),
        value: analytics.sleepMoodCorrelation,
      ),
      _CorrelationCard(
        label: l10n.tr('analytics_dashboard_correlation_focus_mood'),
        value: analytics.focusMoodCorrelation,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;
        if (isWide) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i != cards.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              cards[i],
              if (i != cards.length - 1) const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _CorrelationCard extends StatelessWidget {
  const _CorrelationCard({required this.label, required this.value});

  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final descriptor = _describeCorrelation(value, l10n);
    final formatted = value == null ? '—' : value!.toStringAsFixed(2);

    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Text(
            formatted,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(descriptor, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }

  String _describeCorrelation(double? value, AppLocalizations l10n) {
    if (value == null) {
      return l10n.tr('analytics_dashboard_correlation_neutral');
    }
    if (value >= 0.35) {
      return l10n.tr('analytics_dashboard_correlation_positive');
    }
    if (value <= -0.35) {
      return l10n.tr('analytics_dashboard_correlation_negative');
    }
    return l10n.tr('analytics_dashboard_correlation_neutral');
  }
}

class _HighlightsRow extends StatelessWidget {
  const _HighlightsRow({required this.analytics});

  final CrossDomainAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dateFormat = DateFormat.MMMd(l10n.locale.toLanguageTag());

    String formatOrDash(DateTime? date) {
      if (date == null) {
        return l10n.tr('analytics_dashboard_highlight_missing');
      }
      return dateFormat.format(date);
    }

    final cards = [
      _HighlightCard(
        icon: Icons.bolt,
        title: l10n.tr('analytics_dashboard_highlight_focus'),
        value: formatOrDash(analytics.highlights.bestFocusDate),
        color: AppTheme.brandPrimary,
      ),
      _HighlightCard(
        icon: Icons.nightlight_round,
        title: l10n.tr('analytics_dashboard_highlight_sleep'),
        value: formatOrDash(analytics.highlights.bestSleepDate),
        color: AppTheme.brandSecondary,
      ),
      _HighlightCard(
        icon: Icons.sentiment_dissatisfied_outlined,
        title: l10n.tr('analytics_dashboard_highlight_mood'),
        value: formatOrDash(analytics.highlights.lowMoodDate),
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;
        if (isWide) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i != cards.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              cards[i],
              if (i != cards.length - 1) const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: Row(
        children: [
          AppIconBadge(
            icon: icon,
            size: 40,
            iconSize: 20,
            borderRadius: 999,
            backgroundColor: color.withValues(alpha: 0.12),
            foregroundColor: color,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricsChart extends StatelessWidget {
  const _MetricsChart({required this.points});

  final List<CrossDomainDataPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: SizedBox(
        height: 220,
        child: CustomPaint(
          painter: _MultiMetricChartPainter(
            points: points,
            focusColor: AppTheme.brandPrimary,
            sleepColor: AppTheme.brandSecondary,
            moodColor: theme.colorScheme.onSurfaceVariant,
            gridColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.48),
          ),
        ),
      ),
    );
  }
}

class _MultiMetricChartPainter extends CustomPainter {
  _MultiMetricChartPainter({
    required this.points,
    required this.focusColor,
    required this.sleepColor,
    required this.moodColor,
    required this.gridColor,
  });

  final List<CrossDomainDataPoint> points;
  final Color focusColor;
  final Color sleepColor;
  final Color moodColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }
    final focusMax = points.fold<int>(
      0,
      (maxValue, point) =>
          point.focusMinutes > maxValue ? point.focusMinutes : maxValue,
    );
    final sleepMax = points.fold<int>(
      0,
      (maxValue, point) =>
          point.sleepMinutes > maxValue ? point.sleepMinutes : maxValue,
    );
    final moodMax = points.fold<double>(
      0,
      (maxValue, point) =>
          point.moodScore != null && point.moodScore! > maxValue
              ? point.moodScore!
              : maxValue,
    );

    final focusScale = focusMax == 0 ? 1 : focusMax.toDouble();
    final sleepScale = sleepMax == 0 ? 1 : sleepMax.toDouble();
    final moodScale = moodMax == 0 ? 1 : moodMax;

    final dxStep = points.length == 1 ? 0.0 : size.width / (points.length - 1);

    final focusPath = Path();
    final sleepPath = Path();
    final moodPath = Path();

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final x = dxStep * i;
      final focusRatio = (point.focusMinutes / focusScale).clamp(0.0, 1.0);
      final sleepRatio = (point.sleepMinutes / sleepScale).clamp(0.0, 1.0);
      final moodScore = point.moodScore ?? 0.5;
      final moodRatio = (moodScore / moodScale).clamp(0.0, 1.0);

      final focusY = size.height - (focusRatio * size.height);
      final sleepY = size.height - (sleepRatio * size.height);
      final moodY = size.height - (moodRatio * size.height);

      if (i == 0) {
        focusPath.moveTo(x, focusY);
        sleepPath.moveTo(x, sleepY);
        moodPath.moveTo(x, moodY);
      } else {
        focusPath.lineTo(x, focusY);
        sleepPath.lineTo(x, sleepY);
        moodPath.lineTo(x, moodY);
      }
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 1; i <= 4; i++) {
      final y = size.height * (i / 5);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final focusPaint = Paint()
      ..color = focusColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final sleepPaint = Paint()
      ..color = sleepColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final moodPaint = Paint()
      ..color = moodColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    if (points.length == 1) {
      final point = points.first;
      final focusRatio = (point.focusMinutes / focusScale).clamp(0.0, 1.0);
      final sleepRatio = (point.sleepMinutes / sleepScale).clamp(0.0, 1.0);
      final moodRatio = ((point.moodScore ?? 0.5) / moodScale).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(0, size.height - (focusRatio * size.height)),
        4,
        focusPaint..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        Offset(0, size.height - (sleepRatio * size.height)),
        4,
        sleepPaint..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        Offset(0, size.height - (moodRatio * size.height)),
        4,
        moodPaint..style = PaintingStyle.fill,
      );
    } else {
      canvas.drawPath(focusPath, focusPaint);
      canvas.drawPath(sleepPath, sleepPaint);
      canvas.drawPath(moodPath, moodPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MultiMetricChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.focusColor != focusColor ||
        oldDelegate.sleepColor != sleepColor ||
        oldDelegate.moodColor != moodColor ||
        oldDelegate.gridColor != gridColor;
  }
}

class _LegendBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _LegendChip(
          color: AppTheme.brandPrimary,
          label: l10n.tr('analytics_dashboard_chart_label_focus'),
        ),
        _LegendChip(
          color: AppTheme.brandSecondary,
          label: l10n.tr('analytics_dashboard_chart_label_sleep'),
        ),
        _LegendChip(
          color: theme.colorScheme.onSurfaceVariant,
          label: l10n.tr('analytics_dashboard_chart_label_mood'),
        ),
      ],
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AppStatusBadge(
      label: label,
      backgroundColor: color.withValues(alpha: 0.14),
      foregroundColor: color,
    );
  }
}

class _DataTable extends StatelessWidget {
  const _DataTable({required this.points});

  final List<CrossDomainDataPoint> points;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dateFormat = DateFormat.MMMd(l10n.locale.toLanguageTag());
    final moodFormat = NumberFormat.percentPattern(l10n.locale.toLanguageTag());

    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            DataColumn(
              label: Text(l10n.tr('analytics_dashboard_table_header_date')),
            ),
            DataColumn(
              label: Text(l10n.tr('analytics_dashboard_table_header_focus')),
            ),
            DataColumn(
              label: Text(l10n.tr('analytics_dashboard_table_header_sleep')),
            ),
            DataColumn(
              label: Text(l10n.tr('analytics_dashboard_table_header_mood')),
            ),
            DataColumn(
              label: Text(
                l10n.tr('analytics_dashboard_table_header_journal_sleep'),
              ),
            ),
          ],
          rows: points
              .map(
                (point) => DataRow(
                  cells: [
                    DataCell(Text(dateFormat.format(point.date))),
                    DataCell(Text('${point.focusMinutes}')),
                    DataCell(Text('${point.sleepMinutes}')),
                    DataCell(
                      Text(
                        point.moodScore == null
                            ? '—'
                            : moodFormat.format(point.moodScore),
                      ),
                    ),
                    DataCell(
                      Text(
                        point.journalSleepHours == null
                            ? '—'
                            : point.journalSleepHours!.toStringAsFixed(1),
                      ),
                    ),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.range, required this.onRangeChanged});

  final CrossDomainRange range;
  final ValueChanged<CrossDomainRange> onRangeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RangeSelector(range: range, onChanged: onRangeChanged),
          const SizedBox(height: 32),
          Expanded(
            child: Center(
              child: AppFeedbackCard(
                icon: Icons.insights_outlined,
                message: l10n.tr('analytics_dashboard_empty'),
                backgroundColor:
                    AppTheme.brandSecondary.withValues(alpha: 0.16),
                foregroundColor: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: AppFeedbackCard(
          icon: Icons.error_outline_rounded,
          message: message,
          backgroundColor: Theme.of(context)
              .colorScheme
              .errorContainer
              .withValues(alpha: 0.38),
          foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
        ),
      ),
    );
  }
}
