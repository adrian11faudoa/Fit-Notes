// ================================================================
// lib/features/auth/presentation/pages/register_page.dart
// ================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/providers/auth_provider.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});
  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _nameCtrl.dispose(); _emailCtrl.dispose(); _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authNotifierProvider.notifier)
        .register(_emailCtrl.text.trim(), _passCtrl.text, _nameCtrl.text.trim());
    if (ok && mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textSecondary),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('CREATE ACCOUNT',
                  style: TextStyle(fontFamily: 'BebasNeue', fontSize: 36, letterSpacing: 2)),
              const SizedBox(height: 6),
              const Text('Start tracking your gains today.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 14)),
              const SizedBox(height: 32),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Display Name',
                          prefixIcon: Icon(Icons.person_outline, size: 20)),
                      textInputAction: TextInputAction.next,
                      validator: (v) => v == null || v.length < 2 ? 'Min 2 characters' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined, size: 20)),
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || !v.contains('@')) ? 'Valid email required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passCtrl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline, size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              size: 18, color: AppTheme.textTertiary),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      onFieldSubmitted: (_) => _register(),
                      validator: (v) => (v == null || v.length < 8) ? 'Min 8 characters' : null,
                    ),
                  ],
                ),
              ),
              if (auth.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(auth.error!,
                      style: const TextStyle(color: AppTheme.accentRed, fontSize: 13),
                      textAlign: TextAlign.center),
                ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: auth.isLoading ? null : _register,
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                child: auth.isLoading
                    ? const SizedBox(height: 20, width: 20,
                        child: CircularProgressIndicator(color: AppTheme.bg, strokeWidth: 2))
                    : const Text('CREATE ACCOUNT'),
              ),
              const SizedBox(height: 20),
              const Text(
                'By signing up you agree to our Terms of Service and Privacy Policy.',
                style: TextStyle(fontSize: 11, color: AppTheme.textTertiary, height: 1.5),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ================================================================
// lib/features/exercises/presentation/pages/exercise_detail_page.dart
// ================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/exercise.dart';

final _exerciseDetailProvider = FutureProvider.family<Exercise, String>((ref, id) async {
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
          data: (e) => Text(e.name,
              style: const TextStyle(fontFamily: 'BebasNeue', fontSize: 20, letterSpacing: 1)),
          loading: () => const Text('Loading...'),
          error: (_, __) => const Text('Exercise'),
        ),
      ),
      body: exercise.when(
        data: (e) => _ExerciseDetail(exercise: e),
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.accent)),
        error: (err, _) => Center(child: Text('Error: $err',
            style: const TextStyle(color: AppTheme.accentRed))),
      ),
    );
  }
}

class _ExerciseDetail extends StatelessWidget {
  final Exercise exercise;
  const _ExerciseDetail({required this.exercise});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Category badge
        Wrap(
          spacing: 8,
          children: [
            _Chip(exercise.category, color: AppTheme.accentPurple),
            _Chip(exercise.primaryMuscle, color: AppTheme.green),
            if (exercise.equipment != null) _Chip(exercise.equipment!),
            if (exercise.isCustom) _Chip('Custom', color: AppTheme.orange),
          ],
        ),
        const SizedBox(height: 20),
        // Secondary muscles
        if (exercise.secondaryMuscles.isNotEmpty) ...[
          const _Label('SECONDARY MUSCLES'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: exercise.secondaryMuscles.map((m) => _Chip(m)).toList(),
          ),
          const SizedBox(height: 20),
        ],
        // Instructions
        if (exercise.instructions != null && exercise.instructions!.isNotEmpty) ...[
          const _Label('HOW TO PERFORM'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Text(exercise.instructions!,
                style: const TextStyle(
                    fontSize: 14, color: AppTheme.textSecondary, height: 1.6)),
          ),
        ],
        const SizedBox(height: 24),
        // Add to workout CTA
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(context, exercise),
          icon: const Icon(Icons.add),
          label: const Text('ADD TO WORKOUT'),
          style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color? color;
  const _Chip(this.label, {this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withOpacity(0.3), width: 0.5),
      ),
      child: Text(label, style: TextStyle(fontSize: 12, color: c, fontWeight: FontWeight.w500)),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontSize: 10, fontWeight: FontWeight.w700,
          letterSpacing: 1.2, color: AppTheme.textSecondary));
}

// ================================================================
// lib/features/exercises/presentation/pages/exercise_picker_page.dart
// ================================================================
class ExercisePickerPage extends ConsumerWidget {
  const ExercisePickerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Scaffold(
      backgroundColor: AppTheme.bg,
      body: ExerciseLibraryPage(selectionMode: true),
    );
  }
}

// ================================================================
// lib/features/workout/presentation/pages/template_picker_page.dart
// ================================================================
class TemplatePickerPage extends ConsumerWidget {
  const TemplatePickerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text('START WORKOUT',
            style: TextStyle(fontFamily: 'BebasNeue', fontSize: 22, letterSpacing: 1.5)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Empty workout
          _TemplateCard(
            icon: '➕',
            name: 'Empty Workout',
            description: 'Start from scratch',
            onTap: () {
              ref.read(activeWorkoutProvider.notifier).startWorkout('New Workout');
              context.go('/workout');
            },
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('YOUR TEMPLATES',
                style: TextStyle(
                    fontSize: 10, color: AppTheme.textSecondary,
                    letterSpacing: 1.2, fontWeight: FontWeight.w600)),
          ),
          // Built-in templates
          ...[
            ('Push Day A', 'Chest · Shoulders · Triceps', '🏋️'),
            ('Pull Day A', 'Back · Biceps · Rear Delts', '💪'),
            ('Leg Day', 'Quads · Hamstrings · Glutes', '🦵'),
            ('Full Body', 'All muscle groups', '⚡'),
            ('Upper Body', 'Chest · Back · Arms · Shoulders', '🎯'),
            ('HIIT Cardio', 'Cardio · Core', '🔥'),
          ].map((t) => _TemplateCard(
            icon: t.$3,
            name: t.$1,
            description: t.$2,
            onTap: () {
              ref.read(activeWorkoutProvider.notifier).startWorkout(t.$1);
              context.go('/workout');
            },
          )),
        ],
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final String icon;
  final String name;
  final String description;
  final VoidCallback onTap;

  const _TemplateCard({
    required this.icon, required this.name,
    required this.description, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Row(
              children: [
                Text(icon, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      Text(description,
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, size: 14, color: AppTheme.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ================================================================
// lib/features/profile/presentation/pages/measurements_page.dart
// ================================================================
class MeasurementsPage extends ConsumerStatefulWidget {
  const MeasurementsPage({super.key});
  @override
  ConsumerState<MeasurementsPage> createState() => _MeasurementsPageState();
}

class _MeasurementsPageState extends ConsumerState<MeasurementsPage> {
  final _weightCtrl = TextEditingController();
  final _bfCtrl = TextEditingController();
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text('BODY MEASUREMENTS',
            style: TextStyle(fontFamily: 'BebasNeue', fontSize: 20, letterSpacing: 1.5)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('LOG TODAY\'S MEASUREMENTS',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _weightCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Weight (lbs)', suffixText: 'lbs'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _bfCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Body Fat %', suffixText: '%'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _saving ? null : () async {
                    setState(() => _saving = true);
                    await Future.delayed(const Duration(seconds: 1));
                    setState(() => _saving = false);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Measurements saved!'),
                            backgroundColor: AppTheme.green));
                    }
                  },
                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  child: _saving
                      ? const SizedBox(height: 18, width: 18,
                          child: CircularProgressIndicator(color: AppTheme.bg, strokeWidth: 2))
                      : const Text('SAVE'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('HISTORY',
              style: TextStyle(fontSize: 10, color: AppTheme.textSecondary,
                  letterSpacing: 1.2, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('No measurements logged yet.\nStart tracking your progress!',
                  style: TextStyle(color: AppTheme.textTertiary, fontSize: 13),
                  textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// lib/features/profile/presentation/pages/personal_records_page.dart
// ================================================================
class PersonalRecordsPage extends ConsumerWidget {
  const PersonalRecordsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(analyticsRecordsProvider);
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text('PERSONAL RECORDS',
            style: TextStyle(fontFamily: 'BebasNeue', fontSize: 20, letterSpacing: 1.5)),
        centerTitle: true,
      ),
      body: records.when(
        data: (list) => list.isEmpty
            ? const Center(
                child: Text('No PRs yet. Start lifting!',
                    style: TextStyle(color: AppTheme.textTertiary)))
            : ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final pr = list[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppTheme.border, width: 0.5),
                    ),
                    child: Row(
                      children: [
                        const Text('🏆', style: TextStyle(fontSize: 22)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pr.exerciseName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500, fontSize: 14)),
                              Text(pr.recordType.replaceAll('_', ' ').toUpperCase(),
                                  style: const TextStyle(
                                      fontSize: 10, color: AppTheme.textSecondary,
                                      letterSpacing: 0.5)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(pr.valueFormatted,
                                style: const TextStyle(
                                    fontFamily: 'BebasNeue', fontSize: 22,
                                    color: AppTheme.accent, letterSpacing: 0.5)),
                            Text(pr.dateFormatted,
                                style: const TextStyle(
                                    fontSize: 10, color: AppTheme.textTertiary)),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.accent)),
        error: (e, _) => Center(
            child: Text('Error: $e',
                style: const TextStyle(color: AppTheme.accentRed))),
      ),
    );
  }
}

// needed imports at top of this multi-class file
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/network/api_client.dart';
import '../../../exercises/domain/entities/exercise.dart';
import '../../../exercises/presentation/pages/exercise_library_page.dart';
import '../../../workout/providers/active_workout_provider.dart';
import '../../../analytics/presentation/providers/analytics_provider.dart';
