// lib/features/exercises/presentation/pages/exercise_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/exercise.dart';

final _exerciseDetailProvider =
    FutureProvider.family<Exercise, String>((ref, id) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get('/exercises/$id');
  return Exercise.fromJson(res.data as Map<String, dynamic>);
});

class ExerciseDetailPage extends ConsumerWidget {
  final String exerciseId;
  const ExerciseDetailPage({super.key, required this.exerciseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(_exerciseDetailProvider(exerciseId));

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: exercise.when(
          data: (e) => Text(
            e.name,
            style: const TextStyle(
                fontFamily: 'BebasNeue', fontSize: 20, letterSpacing: 1),
          ),
          loading: () => const Text('Loading...'),
          error: (_, __) => const Text('Exercise'),
        ),
        actions: [
          // Add to workout shortcut
          exercise.when(
            data: (e) => TextButton.icon(
              onPressed: () => Navigator.pop(context, e),
              icon: const Icon(Icons.add, size: 18, color: AppTheme.accent),
              label: const Text('Add',
                  style: TextStyle(color: AppTheme.accent, fontSize: 13)),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: exercise.when(
        data: (e) => _ExerciseDetailBody(exercise: e),
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.accent)),
        error: (err, _) => Center(
            child: Text('Error: $err',
                style: const TextStyle(color: AppTheme.accentRed))),
      ),
    );
  }
}

class _ExerciseDetailBody extends StatelessWidget {
  final Exercise exercise;
  const _ExerciseDetailBody({required this.exercise});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Muscle badges
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _Badge(exercise.category, color: AppTheme.accentPurple),
            _Badge(exercise.primaryMuscle, color: AppTheme.green),
            if (exercise.equipment != null)
              _Badge(exercise.equipment!),
            if (exercise.isCustom)
              _Badge('Custom', color: AppTheme.orange),
          ],
        ),
        const SizedBox(height: 20),

        // Exercise type
        _InfoRow(
          icon: Icons.fitness_center,
          label: 'Type',
          value: _formatExerciseType(exercise.exerciseType),
        ),

        // Secondary muscles
        if (exercise.secondaryMuscles.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _SectionLabel('SECONDARY MUSCLES'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: exercise.secondaryMuscles
                .map((m) => _Badge(m))
                .toList(),
          ),
        ],

        // Instructions
        if (exercise.instructions != null &&
            exercise.instructions!.isNotEmpty) ...[
          const SizedBox(height: 20),
          const _SectionLabel('HOW TO PERFORM'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Text(
              exercise.instructions!,
              style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                  height: 1.65),
            ),
          ),
        ],

        // Tips section
        const SizedBox(height: 20),
        const _SectionLabel('COACHING TIPS'),
        const SizedBox(height: 10),
        ..._tipsFor(exercise.category).map((tip) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('→ ',
                  style: TextStyle(
                      color: AppTheme.accentPurple,
                      fontWeight: FontWeight.bold,
                      fontSize: 14)),
              Expanded(
                child: Text(tip,
                    style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                        height: 1.45)),
              ),
            ],
          ),
        )),

        const SizedBox(height: 28),

        // CTA
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(context, exercise),
          icon: const Icon(Icons.add),
          label: const Text('ADD TO CURRENT WORKOUT'),
          style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(52)),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44)),
          child: const Text('Back to Library'),
        ),
      ],
    );
  }

  String _formatExerciseType(String type) => switch (type) {
        'weight_reps'     => 'Weight & Reps',
        'bodyweight_reps' => 'Bodyweight Reps',
        'duration'        => 'Timed Hold',
        'distance'        => 'Distance',
        'cardio'          => 'Cardio',
        _                 => type,
      };

  List<String> _tipsFor(String category) => switch (category) {
        'Chest' => [
          'Keep shoulder blades retracted and depressed throughout the movement.',
          'Drive through the full range of motion — don\'t cut the rep short.',
          'Control the eccentric (lowering) for 2–3 seconds for maximum tension.',
        ],
        'Back' => [
          'Think "elbows to pockets" to maximize lat engagement.',
          'Avoid shrugging — keep shoulders packed down and back.',
          'Initiate every pull with a shoulder blade retraction before arm movement.',
        ],
        'Legs' => [
          'Brace your core like you\'re about to take a punch before the rep.',
          'Drive your knees in line with your toes throughout the movement.',
          'Full range of motion = full muscle development. Don\'t quarter-rep.',
        ],
        'Shoulders' => [
          'Keep your ribs down — don\'t arch your lower back to press more weight.',
          'Control the descent; the negative builds just as much muscle.',
          'For lateral raises: slight forward lean and external rotation at the top.',
        ],
        _ => [
          'Warm up the joint with lighter sets before working weight.',
          'Focus on the mind-muscle connection — feel the target muscle working.',
          'Log every set consistently for accurate progress tracking.',
        ],
      };
}

class _Badge extends StatelessWidget {
  final String label;
  final Color? color;
  const _Badge(this.label, {this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withOpacity(0.35), width: 0.5),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 12,
              color: c,
              fontWeight: FontWeight.w500)),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: AppTheme.textSecondary));
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.textTertiary),
        const SizedBox(width: 8),
        Text('$label: ',
            style: const TextStyle(
                fontSize: 13, color: AppTheme.textSecondary)),
        Text(value,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppTheme.textPrimary)),
      ],
    );
  }
}
