part of 'timer_page.dart';

class _TimerStatusCard extends StatelessWidget {
  const _TimerStatusCard({
    required this.segment,
    required this.segmentProgress,
    required this.totalProgress,
    required this.state,
    required this.l10n,
  });

  final TimerSegment segment;
  final double segmentProgress;
  final double totalProgress;
  final TimerState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                segment.labelFor(l10n),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              width: 180,
              child: Semantics(
                label: l10n.tr('timer_status_segment_remaining'),
                value: _formatTime(state.segmentRemainingSeconds),
                liveRegion: true,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: segmentProgress.clamp(0, 1),
                      strokeWidth: 12,
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatTime(state.segmentRemainingSeconds),
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.tr('timer_status_segment_remaining'),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.tr('timer_segment_progress_label')),
                const SizedBox(height: 4),
                LinearProgressIndicator(value: segmentProgress.clamp(0, 1)),
                const SizedBox(height: 12),
                Text(l10n.tr('timer_progress_overall')),
                const SizedBox(height: 4),
                LinearProgressIndicator(value: totalProgress.clamp(0, 1)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SoundControlsCard extends StatelessWidget {
  const _SoundControlsCard({
    required this.isSoundEnabled,
    required this.currentProfile,
    required this.onToggle,
  });

  final bool isSoundEnabled;
  final String? currentProfile;
  final Future<void> Function() onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return GlassCard(
      padding: EdgeInsets.zero,
      child: SwitchListTile(
        value: isSoundEnabled,
        onChanged: (_) => onToggle(),
        title: Text(l10n.tr('timer_sound_switch_title')),
        subtitle: Text(
          isSoundEnabled
              ? l10n.tr('timer_sound_switch_enabled', {
                  'profile':
                      currentProfile ?? l10n.tr('timer_sound_profile_default'),
                })
              : l10n.tr('timer_sound_switch_disabled'),
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
  }
}

class _WorkoutNavigatorOverlay extends StatelessWidget {
  const _WorkoutNavigatorOverlay({required this.state});

  final TimerState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final route = localizeWorkoutNavigatorRoute(state.navigatorRoute!, l10n);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final elapsed = state.sessionStartedAt != null
        ? now.difference(state.sessionStartedAt!)
        : Duration.zero;
    final lastCueMessage = state.navigatorLastCueMessage;
    final lastCueAt = state.navigatorLastCueAt;
    final lastCueAgo = lastCueAt != null ? now.difference(lastCueAt) : null;
    final total = route.totalDuration > Duration.zero
        ? route.totalDuration
        : Duration(minutes: route.estimatedMinutes.round().clamp(5, 240));
    final progress = total.inSeconds == 0
        ? 0.0
        : (elapsed.inSeconds / total.inSeconds).clamp(0.0, 1.0);
    final remaining = total - elapsed;
    final nextCue = route.voiceCues
        .where((cue) => cue.offset > elapsed)
        .fold<WorkoutNavigatorCue?>(
          null,
          (previous, cue) =>
              previous == null || cue.offset < previous.offset ? cue : previous,
        );

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        route.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(route.description),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _InfoBadge(
                      icon: Icons.social_distance_outlined,
                      label: l10n.tr('workoutNavigatorUnitKm', {
                        'value': route.distanceKm.toStringAsFixed(1),
                      }),
                    ),
                    const SizedBox(height: 8),
                    _InfoBadge(
                      icon: Icons.schedule_outlined,
                      label: l10n.tr('workoutNavigatorDurationMinutes', {
                        'minutes': '${route.estimatedMinutes.round()}',
                      }),
                    ),
                  ],
                ),
              ],
            ),
            if (route.mapAssetPath != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  route.mapAssetPath!,
                  fit: BoxFit.cover,
                  height: 160,
                  width: double.infinity,
                  errorBuilder: (context, error, stack) => Container(
                    height: 160,
                    alignment: Alignment.center,
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: Text(
                      l10n.tr('workoutNavigatorMapPlaceholder'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 8),
            Text(
              remaining.isNegative
                  ? l10n.tr('timer_nav_session_complete')
                  : l10n.tr('timer_nav_time_remaining', {
                      'time': _formatRemaining(remaining, l10n),
                    }),
              style: theme.textTheme.bodySmall,
            ),
            if (state.navigatorTarget != null) ...[
              const SizedBox(height: 12),
              Text(
                state.navigatorTarget!.type == WorkoutTargetType.distance
                    ? l10n.tr('timer_nav_target_distance', {
                        'distance':
                            state.navigatorTarget!.value.toStringAsFixed(1),
                      })
                    : l10n.tr('timer_nav_target_duration', {
                        'minutes':
                            state.navigatorTarget!.value.toStringAsFixed(0),
                      }),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.record_voice_over_outlined, size: 18),
                const SizedBox(width: 6),
                Text(
                  state.navigatorVoiceEnabled
                      ? l10n.tr('timer_nav_voice_on')
                      : l10n.tr('timer_nav_voice_off'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            if (lastCueMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(
                    alpha: 0.6,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('timer_nav_last_cue', {
                        'ago': _formatCueAgo(lastCueAgo, l10n),
                      }),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(lastCueMessage),
                  ],
                ),
              ),
            ],
            if (nextCue != null) ...[
              const SizedBox(height: 12),
              Text(
                l10n.tr('timer_nav_next_cue_in', {
                  'time': _formatRemaining(nextCue.offset - elapsed, l10n),
                }),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(nextCue.message),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: Colors.transparent,
                    builder: (context) => SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        child: GlassCard(
                          padding: const EdgeInsets.all(24),
                          borderRadius: 24,
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: Container(
                                    width: 44,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.outline.withValues(
                                            alpha: 0.3,
                                          ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                AppSectionHeader(
                                  title: l10n.tr(
                                    'workoutNavigatorOfflineButton',
                                  ),
                                  action: const AppIconBadge(
                                    icon: Icons.offline_pin_outlined,
                                    size: 44,
                                    iconSize: 20,
                                    borderRadius: 14,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                AppInfoBanner(
                                  icon: Icons.info_outline,
                                  message: route.offlineSummary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.offline_pin_outlined),
                label: Text(l10n.tr('workoutNavigatorOfflineButton')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCueAgo(Duration? duration, AppLocalizations l10n) {
    if (duration == null || duration.isNegative || duration.inSeconds <= 1) {
      return l10n.tr('timer_nav_just_now');
    }
    if (duration.inMinutes == 0) {
      return l10n.tr('timer_nav_seconds_ago', {
        'seconds': '${duration.inSeconds}',
      });
    }
    if (duration.inHours == 0) {
      return l10n.tr('timer_nav_minutes_ago', {
        'minutes': '${duration.inMinutes}',
      });
    }
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (minutes == 0) {
      return l10n.tr('timer_nav_hours_ago', {'hours': '$hours'});
    }
    return l10n.tr('timer_nav_hours_minutes_ago', {
      'hours': '$hours',
      'minutes': '$minutes',
    });
  }

  String _formatRemaining(Duration duration, AppLocalizations l10n) {
    if (duration.isNegative) {
      return l10n.tr('timer_nav_remaining_clock', {
        'minutes': '00',
        'seconds': '00',
      });
    }
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    if (minutes >= 60) {
      final hours = duration.inHours;
      final remainingMinutes = minutes.remainder(60);
      return l10n.tr('timer_nav_remaining_hours_minutes', {
        'hours': '$hours',
        'minutes': '$remainingMinutes',
      });
    }
    return l10n.tr('timer_nav_remaining_clock', {
      'minutes': minutes.toString().padLeft(2, '0'),
      'seconds': seconds.toString().padLeft(2, '0'),
    });
  }
}

class _NavigatorSummaryCard extends StatelessWidget {
  const _NavigatorSummaryCard({required this.summary});

  final NavigatorCompletionSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    WorkoutNavigatorRoute? matchedRoute;
    for (final route in workoutNavigatorRoutes) {
      if (route.id == summary.routeId) {
        matchedRoute = localizeWorkoutNavigatorRoute(route, l10n);
        break;
      }
    }
    final routeLabel = matchedRoute?.title ??
        localizedWorkoutRouteLabelFromId(summary.routeId, l10n);

    final duration = Duration(seconds: summary.elapsedSeconds);
    final durationLabel = _formatDuration(duration, l10n);
    final voiceLabel = summary.voiceGuidanceEnabled
        ? l10n.tr('timer_nav_state_on')
        : l10n.tr('timer_nav_state_off');
    final checklistLabel = summary.checklistCheckedCount == 1
        ? l10n.tr('timer_nav_checklist_count_one')
        : l10n.tr('timer_nav_checklist_count_other', {
            'count': '${summary.checklistCheckedCount}',
          });
    String? targetLabel;
    if (summary.targetType != null && summary.targetValue != null) {
      targetLabel = summary.targetType == WorkoutTargetType.distance
          ? l10n.tr('timer_nav_target_distance_value', {
              'distance': summary.targetValue!.toStringAsFixed(1),
            })
          : l10n.tr('timer_nav_target_duration_value', {
              'minutes': summary.targetValue!.toStringAsFixed(0),
            });
    }
    final completedTime = TimeOfDay.fromDateTime(summary.completedAt);

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('timer_nav_summary_title'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.tr('timer_nav_summary_completed_at', {
                        'time': completedTime.format(context),
                      }),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                if (routeLabel != null)
                  _InfoBadge(
                    icon: Icons.route_outlined,
                    label: routeLabel,
                  ),
              ],
            ),
            if (routeLabel == null) ...[
              const SizedBox(height: 8),
              Text(summary.routeId, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _InfoBadge(
                  icon: Icons.schedule_outlined,
                  label: l10n.tr('timer_nav_summary_duration', {
                    'duration': durationLabel,
                  }),
                ),
                if (targetLabel != null)
                  _InfoBadge(
                    icon: Icons.flag_outlined,
                    label: l10n.tr('timer_nav_summary_target', {
                      'target': targetLabel,
                    }),
                  ),
                _InfoBadge(
                  icon: Icons.record_voice_over_outlined,
                  label: l10n.tr('timer_nav_summary_voice', {
                    'state': voiceLabel,
                  }),
                ),
                _InfoBadge(
                  icon: Icons.checklist_rtl_outlined,
                  label: l10n.tr('timer_nav_summary_checklist', {
                    'count': checklistLabel,
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration value, AppLocalizations l10n) {
    if (value.inHours > 0) {
      final hours = value.inHours;
      final minutes = value.inMinutes.remainder(60);
      if (minutes == 0) {
        return l10n.tr('duration_hours_only', {'hours': '$hours'});
      }
      return l10n.tr('duration_hours_minutes', {
        'hours': '$hours',
        'minutes': '$minutes',
      });
    }
    if (value.inMinutes > 0) {
      final minutes = value.inMinutes;
      final seconds = value.inSeconds.remainder(60);
      if (seconds == 0) {
        return l10n.tr('duration_minutes_only', {'minutes': '$minutes'});
      }
      return l10n.tr('duration_minutes_seconds', {
        'minutes': '$minutes',
        'seconds': '$seconds',
      });
    }
    return l10n.tr('duration_seconds_only', {
      'seconds': '${value.inSeconds}',
    });
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = scheme.surfaceContainerHighest.withValues(
      alpha: theme.brightness == Brightness.dark ? 0.25 : 0.4,
    );
    final textStyle = theme.textTheme.labelLarge?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: scheme.primary.withValues(alpha: 0.9)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: textStyle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentTimelineCard extends StatelessWidget {
  const _SegmentTimelineCard({required this.state});

  final TimerState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.tr('timer_segment_timeline_title'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                final segment = state.segments[index];
                final isCurrent = index == state.currentSegmentIndex;
                final completed = index < state.currentSegmentIndex;
                final tileColor = completed
                    ? theme.colorScheme.secondaryContainer
                    : isCurrent
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surface;
                return Container(
                  decoration: BoxDecoration(
                    color: tileColor.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    selected: isCurrent,
                    leading: Icon(
                      completed
                          ? Icons.check_circle
                          : isCurrent
                              ? Icons.play_arrow
                              : Icons.circle_outlined,
                      color: isCurrent
                          ? theme.colorScheme.primary
                          : completed
                              ? AppTheme.brandSecondary
                              : theme.colorScheme.onSurfaceVariant,
                    ),
                    title: Text(segment.labelFor(l10n)),
                    subtitle: Text(
                      '${_segmentTypeLabel(segment.type, l10n)} • ${l10n.tr('session_duration_minutes', {
                            'minutes': '${segment.duration.inMinutes}'
                          })}',
                    ),
                    trailing: isCurrent
                        ? Text(_formatTime(state.segmentRemainingSeconds))
                        : Text(
                            l10n.tr('session_duration_minutes', {
                              'minutes': '${segment.duration.inMinutes}',
                            }),
                          ),
                  ),
                );
              },
              separatorBuilder: (_, index) => const SizedBox(height: 8),
              itemCount: state.segments.length,
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerControlBar extends StatelessWidget {
  const _TimerControlBar({
    required this.state,
    required this.onPrevious,
    required this.onToggle,
    required this.onReset,
    required this.onSkip,
    required this.l10n,
  });

  final TimerState state;
  final VoidCallback onPrevious;
  final Future<void> Function() onToggle;
  final VoidCallback onReset;
  final VoidCallback onSkip;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 24,
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              SizedBox(
                width: 140,
                child: Semantics(
                  button: true,
                  label: l10n.tr('timer_button_previous'),
                  child: OutlinedButton.icon(
                    onPressed: onPrevious,
                    icon: const Icon(Icons.skip_previous),
                    label: Text(l10n.tr('timer_button_previous')),
                  ),
                ),
              ),
              SizedBox(
                width: 180,
                child: Semantics(
                  button: true,
                  label: state.isRunning
                      ? l10n.tr('timer_button_pause')
                      : l10n.tr('timer_button_start'),
                  child: FilledButton.icon(
                    onPressed: onToggle,
                    icon:
                        Icon(state.isRunning ? Icons.pause : Icons.play_arrow),
                    label: Text(
                      state.isRunning
                          ? l10n.tr('timer_button_pause')
                          : l10n.tr('timer_button_start'),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 140,
                child: Semantics(
                  button: true,
                  label: l10n.tr('timer_button_reset'),
                  child: OutlinedButton.icon(
                    onPressed: onReset,
                    icon: const Icon(Icons.restart_alt),
                    label: Text(l10n.tr('timer_button_reset')),
                  ),
                ),
              ),
              SizedBox(
                width: 140,
                child: Semantics(
                  button: true,
                  label: l10n.tr('timer_button_next'),
                  child: OutlinedButton.icon(
                    onPressed: onSkip,
                    icon: const Icon(Icons.skip_next),
                    label: Text(l10n.tr('timer_button_next')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
