// lib/features/workout/presentation/pages/template_picker_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../providers/active_workout_provider.dart';

class TemplatePickerPage extends ConsumerWidget {
  const TemplatePickerPage({super.key});

  static const _templates = [
    (name: 'Push Day A',    desc: 'Chest · Shoulders · Triceps',    emoji: '🏋️'),
    (name: 'Pull Day A',    desc: 'Back · Biceps · Rear Delts',      emoji: '💪'),
    (name: 'Leg Day',       desc: 'Quads · Hamstrings · Glutes',     emoji: '🦵'),
    (name: 'Full Body',     desc: 'All muscle groups',               emoji: '⚡'),
    (name: 'Upper Body',    desc: 'Chest · Back · Arms · Shoulders', emoji: '🎯'),
    (name: 'HIIT Cardio',   desc: 'Cardio · Core · Conditioning',    emoji: '🔥'),
    (name: 'Powerlifting',  desc: 'Squat · Bench · Deadlift',        emoji: '⚙️'),
    (name: 'Hypertrophy',   desc: 'High volume, moderate weight',    emoji: '📈'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text(
          'START WORKOUT',
          style: TextStyle(
              fontFamily: 'BebasNeue', fontSize: 22, letterSpacing: 1.5),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ── Quick start ──────────────────────────────────
          _TemplateCard(
            emoji: '➕',
            name: 'Empty Workout',
            desc: 'Start from scratch, add exercises as you go',
            isHighlighted: true,
            onTap: () {
              ref.read(activeWorkoutProvider.notifier)
                  .startWorkout('New Workout');
              context.go('/workout');
            },
          ),

          const Padding(
            padding: EdgeInsets.fromLTRB(0, 20, 0, 10),
            child: Text(
              'TEMPLATES',
              style: TextStyle(
                  fontSize: 10,
                  color: AppTheme.textSecondary,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600),
            ),
          ),

          // ── Templates ────────────────────────────────────
          ..._templates.map((t) => _TemplateCard(
                emoji: t.emoji,
                name: t.name,
                desc: t.desc,
                onTap: () {
                  ref.read(activeWorkoutProvider.notifier)
                      .startWorkout(t.name);
                  context.go('/workout');
                },
              )),
        ],
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final String emoji;
  final String name;
  final String desc;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _TemplateCard({
    required this.emoji,
    required this.name,
    required this.desc,
    this.isHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isHighlighted
            ? AppTheme.accentPurple.withOpacity(0.12)
            : AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: isHighlighted
                    ? AppTheme.accentPurple.withOpacity(0.4)
                    : AppTheme.border,
                width: isHighlighted ? 1.0 : 0.5,
              ),
            ),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 26)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: isHighlighted
                              ? AppTheme.accent
                              : AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        desc,
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: isHighlighted
                      ? AppTheme.accentPurple
                      : AppTheme.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
