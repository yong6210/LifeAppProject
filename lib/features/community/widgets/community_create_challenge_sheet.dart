import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/community/community_challenge_actions.dart';
import 'package:life_app/features/community/community_ui_helpers.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/community_challenge.dart';
import 'package:life_app/providers/community_challenges_provider.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/product_primitives.dart';

Future<void> showCommunityCreateSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return Consumer(
        builder: (context, ref, _) {
          final templatesAsync = ref.watch(challengeTemplatesProvider);
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
                left: 16,
                right: 16,
                top: 24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: GlassCard(
                    borderRadius: 28,
                    padding: const EdgeInsets.all(24),
                    child: templatesAsync.when(
                      data: (templateCatalog) => CommunityCreateChallengeForm(
                        templateCatalog: templateCatalog,
                      ),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => AppInfoBanner(
                        icon: Icons.error_outline_rounded,
                        message: context.l10n.tr(
                          'generic_error_short',
                          {'error': '$error'},
                        ),
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .errorContainer
                            .withValues(alpha: 0.38),
                        foregroundColor:
                            Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class CommunityCreateChallengeForm extends ConsumerStatefulWidget {
  const CommunityCreateChallengeForm(
      {required this.templateCatalog, super.key});

  final Map<ChallengeTemplate, ChallengeTemplateInfo> templateCatalog;

  @override
  ConsumerState<CommunityCreateChallengeForm> createState() =>
      _CommunityCreateChallengeFormState();
}

class _CommunityCreateChallengeFormState
    extends ConsumerState<CommunityCreateChallengeForm> {
  late ChallengeTemplate _selectedTemplate;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late int _durationDays;
  late int _goalMinutes;
  late ChallengePrivacy _privacy;
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    final templateCatalog = _safeTemplateCatalog();
    _selectedTemplate = templateCatalog.keys.first;
    final info = templateCatalog[_selectedTemplate]!;
    _titleController = TextEditingController(text: info.title);
    _descriptionController = TextEditingController(text: info.description);
    _durationDays = info.defaultDurationDays;
    _goalMinutes = info.defaultGoalMinutes;
    _privacy = ChallengePrivacy.private;
  }

  Map<ChallengeTemplate, ChallengeTemplateInfo> _safeTemplateCatalog() {
    if (widget.templateCatalog.isEmpty) {
      return defaultTemplateCatalog;
    }
    return widget.templateCatalog;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final templateCatalog = _safeTemplateCatalog();
    final activeTemplate = templateCatalog.containsKey(_selectedTemplate)
        ? _selectedTemplate
        : templateCatalog.keys.first;
    final templateInfo = templateCatalog[activeTemplate]!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          child: Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outline.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.groups_rounded,
            color: AppTheme.brandPrimary,
            size: 28,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.tr('community_create_title'),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.tr('community_create_description'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: templateCatalog.keys.map((template) {
            final selected = template == activeTemplate;
            return ChoiceChip(
              label: Text(l10n.tr(communityTemplateNameKey(template))),
              selected: selected,
              onSelected: (value) {
                if (!value) return;
                setState(() {
                  _selectedTemplate = template;
                  final nextInfo = templateCatalog[template]!;
                  _durationDays = nextInfo.defaultDurationDays;
                  _goalMinutes = nextInfo.defaultGoalMinutes;
                  _titleController.text = nextInfo.title;
                  _descriptionController.text = nextInfo.description;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _titleController,
          decoration: InputDecoration(
            labelText: l10n.tr('community_create_name_label'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descriptionController,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: l10n.tr('community_create_description_label'),
          ),
        ),
        const SizedBox(height: 20),
        _SliderRow(
          label: l10n.tr('community_create_duration_label', {
            'days': '$_durationDays',
          }),
          value: _durationDays.toDouble(),
          min: 3,
          max: 30,
          divisions: 27,
          onChanged: (value) => setState(() => _durationDays = value.round()),
        ),
        _SliderRow(
          label: l10n.tr('community_create_goal_label', {
            'minutes': '$_goalMinutes',
          }),
          value: _goalMinutes.toDouble(),
          min: 5,
          max: 120,
          divisions: 23,
          onChanged: (value) =>
              setState(() => _goalMinutes = (value / 5).round() * 5),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<ChallengePrivacy>(
          initialValue: _privacy,
          decoration: InputDecoration(
            labelText: l10n.tr('community_privacy_label'),
          ),
          items: ChallengePrivacy.values
              .map(
                (value) => DropdownMenuItem(
                  value: value,
                  child: Text(l10n.tr(communityPrivacyLabelKey(value))),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() => _privacy = value);
          },
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed:
                _isCreating ? null : () => _createChallenge(templateInfo),
            child: _isCreating
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.tr('community_create_submit')),
          ),
        ),
      ],
    );
  }

  Future<void> _createChallenge(ChallengeTemplateInfo templateInfo) async {
    setState(() => _isCreating = true);
    final l10n = context.l10n;
    final newChallenge = await runCommunityAction<CommunityChallenge>(
      context: context,
      action: () {
        return ref.read(communityChallengesProvider.notifier).createChallenge(
              template: _selectedTemplate,
              title: _titleController.text.trim().isEmpty
                  ? templateInfo.title
                  : _titleController.text.trim(),
              description: _descriptionController.text.trim().isEmpty
                  ? templateInfo.description
                  : _descriptionController.text.trim(),
              durationDays: _durationDays,
              goalMinutes: _goalMinutes,
              privacy: _privacy,
            );
      },
    );

    if (!mounted) {
      return;
    }
    setState(() => _isCreating = false);

    if (newChallenge == null) {
      return;
    }

    Navigator.of(context).pop();
    showCommunityMessageSnackbar(
      context,
      l10n.tr('community_create_success'),
      action: newChallenge.inviteCode == null
          ? null
          : SnackBarAction(
              label: l10n.tr('community_copy_invite'),
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(text: newChallenge.inviteCode!),
                );
              },
            ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
