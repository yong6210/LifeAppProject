import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/cross_domain_analytics_provider.dart';
import 'package:life_app/services/analytics/cross_domain_analytics_service.dart';
import 'package:life_app/services/analytics/cross_domain_exporter.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'cross_domain_dashboard_sections.dart';

class CrossDomainDashboardPage extends ConsumerStatefulWidget {
  const CrossDomainDashboardPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(
      builder: (_) => const CrossDomainDashboardPage(),
    );
  }

  @override
  ConsumerState<CrossDomainDashboardPage> createState() =>
      _CrossDomainDashboardPageState();
}

class _CrossDomainDashboardPageState
    extends ConsumerState<CrossDomainDashboardPage> {
  final _exporter = CrossDomainAnalyticsExporter();
  CrossDomainRange _range = CrossDomainRange.last7Days;

  @override
  Widget build(BuildContext context) {
    final analyticsAsync = ref.watch(crossDomainAnalyticsProvider(_range));
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('analytics_dashboard_title')),
        actions: [
          analyticsAsync.when(
            data: (analytics) => IconButton(
              tooltip: l10n.tr('analytics_dashboard_export'),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => _exportAnalytics(analytics),
            ),
            loading: () => IconButton(
              onPressed: null,
              tooltip: l10n.tr('analytics_dashboard_export'),
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
            error: (error, stackTrace) => IconButton(
              onPressed: null,
              tooltip: l10n.tr('analytics_dashboard_export'),
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
          ),
        ],
      ),
      body: AppPageFrame(
        safeArea: false,
        child: analyticsAsync.when(
          data: (analytics) => _DashboardBody(
            range: _range,
            onRangeChanged: _onRangeChanged,
            analytics: analytics,
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ErrorView(message: '$error'),
        ),
      ),
    );
  }

  void _onRangeChanged(CrossDomainRange value) {
    setState(() => _range = value);
  }

  Future<void> _exportAnalytics(CrossDomainAnalytics analytics) async {
    final l10n = context.l10n;
    try {
      final path = await _exporter.exportToPdf(
        analytics: analytics,
        range: _range,
        l10n: l10n,
      );
      if (!mounted) return;
      _showAnalyticsDashboardMessage(
        context,
        l10n.tr('analytics_dashboard_export_success', {'path': path}),
      );
    } catch (error) {
      if (!mounted) return;
      _showAnalyticsDashboardMessage(
        context,
        l10n.tr('analytics_dashboard_export_error', {'error': '$error'}),
      );
    }
  }
}

void _showAnalyticsDashboardMessage(BuildContext context, String message) {
  showAppMessageSnackBar(context, message);
}
