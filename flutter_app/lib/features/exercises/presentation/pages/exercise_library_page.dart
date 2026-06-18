// lib/features/exercises/presentation/pages/exercise_library_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/exercise.dart';

// ── Filter state ───────────────────────────────────────────────
class ExerciseFilter {
  final String search;
  final String? category;

  const ExerciseFilter({this.search = '', this.category});

  ExerciseFilter copyWith({String? search, String? category, bool clearCategory = false}) =>
      ExerciseFilter(
        search: search ?? this.search,
        category: clearCategory ? null : (category ?? this.category),
      );

  ExerciseQuery get toQuery => ExerciseQuery(
        search: search.isEmpty ? null : search,
        category: category,
      );
}

final _filterProvider = StateProvider<ExerciseFilter>((_) => const ExerciseFilter());

final _filteredExercisesProvider =
    FutureProvider.autoDispose<List<Exercise>>((ref) async {
  final filter = ref.watch(_filterProvider);
  final api = ref.watch(apiClientProvider);
  final res = await api.dio.get('/exercises', queryParameters: {
    if (filter.search.isNotEmpty) 'search': filter.search,
    if (filter.category != null) 'category': filter.category,
    'limit': 100,
  });
  return (res.data['exercises'] as List)
      .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
      .toList();
});

class ExerciseLibraryPage extends ConsumerStatefulWidget {
  /// If non-null, shows an "Add" button instead of navigating to detail
  final bool selectionMode;

  const ExerciseLibraryPage({super.key, this.selectionMode = false});

  @override
  ConsumerState<ExerciseLibraryPage> createState() => _ExerciseLibraryPageState();
}

class _ExerciseLibraryPageState extends ConsumerState<ExerciseLibraryPage> {
  final _searchCtrl = TextEditingController();

  static const _categories = [
    'All', 'Chest', 'Back', 'Legs', 'Shoulders', 'Arms', 'Core', 'Cardio',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(_filterProvider);
    final exercises = ref.watch(_filteredExercisesProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ──────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('EXERCISES',
                        style: TextStyle(
                            fontFamily: 'BebasNeue',
                            fontSize: 28,
                            letterSpacing: 1)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, color: AppTheme.textSecondary),
                    onPressed: () => _showCreateExercise(context),
                    tooltip: 'Create custom exercise',
                  ),
                ],
              ),
            ),

            // ── Search Bar ───────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => ref
                    .read(_filterProvider.notifier)
                    .state = filter.copyWith(search: v),
                decoration: InputDecoration(
                  hintText: 'Search 850+ exercises...',
                  prefixIcon: const Icon(Icons.search, size: 20,
                      color: AppTheme.textTertiary),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18,
                              color: AppTheme.textTertiary),
                          onPressed: () {
                            _searchCtrl.clear();
                            ref.read(_filterProvider.notifier).state =
                                filter.copyWith(search: '');
                          },
                        )
                      : null,
                ),
              ),
            ),

            // ── Category Filter Chips ────────────────────────
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 8),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final cat = _categories[i];
                  final isAll = cat == 'All';
                  final isActive = isAll
                      ? filter.category == null
                      : filter.category == cat;

                  return GestureDetector(
                    onTap: () {
                      ref.read(_filterProvider.notifier).state = filter.copyWith(
                        category: isAll ? null : cat,
                        clearCategory: isAll,
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppTheme.accentPurple
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isActive
                              ? AppTheme.accentPurple
                              : AppTheme.border,
                          width: 0.5,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isActive
                              ? Colors.white
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // ── Exercise List ────────────────────────────────
            Expanded(
              child: exercises.when(
                data: (list) => list.isEmpty
                    ? _EmptyState(
                        search: filter.search,
                        onClear: () {
                          _searchCtrl.clear();
                          ref.read(_filterProvider.notifier).state =
                              const ExerciseFilter();
                        },
                      )
                    : ListView.builder(
                        padding:
                            const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        itemCount: list.length,
                        itemBuilder: (_, i) => _ExerciseItem(
                          exercise: list[i],
                          selectionMode: widget.selectionMode,
                          onSelect: (ex) {
                            if (widget.selectionMode) {
                              Navigator.pop(context, ex);
                            } else {
                              context.push('/library/${ex.id}');
                            }
                          },
                        ),
                      ),
                loading: () => ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  itemCount: 8,
                  itemBuilder: (_, __) => _ExerciseItemSkeleton(),
                ),
                error: (e, _) => Center(
                  child: Text('Error: $e',
                      style: const TextStyle(color: AppTheme.accentRed)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateExercise(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _CreateExerciseSheet(),
    );
  }
}

// ── Exercise List Item ─────────────────────────────────────────
class _ExerciseItem extends StatelessWidget {
  final Exercise exercise;
  final bool selectionMode;
  final ValueChanged<Exercise> onSelect;

  const _ExerciseItem({
    required this.exercise,
    required this.selectionMode,
    required this.onSelect,
  });

  static const _categoryColors = {
    'Chest': AppTheme.accentPurple,
    'Back': AppTheme.green,
    'Legs': AppTheme.accentRed,
    'Shoulders': AppTheme.orange,
    'Arms': AppTheme.accentPurple,
    'Core': AppTheme.orange,
    'Cardio': AppTheme.green,
  };

  static const _categoryIcons = {
    'Chest': Icons.fitness_center,
    'Back': Icons.expand,
    'Legs': Icons.directions_run,
    'Shoulders': Icons.arrow_upward,
    'Arms': Icons.sports_martial_arts,
    'Core': Icons.radio_button_checked,
    'Cardio': Icons.monitor_heart,
  };

  @override
  Widget build(BuildContext context) {
    final color = _categoryColors[exercise.category] ?? AppTheme.accentPurple;
    final icon =
        _categoryIcons[exercise.category] ?? Icons.fitness_center;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: () => onSelect(exercise),
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Row(
              children: [
                // Icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                // Name + tags
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(exercise.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w500, fontSize: 14)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 5,
                        children: [
                          _Tag(exercise.primaryMuscle),
                          if (exercise.equipment != null)
                            _Tag(exercise.equipment!),
                          if (exercise.isCustom) _Tag('Custom', highlight: true),
                        ],
                      ),
                    ],
                  ),
                ),
                // Action
                if (selectionMode)
                  const Icon(Icons.add_circle_outline,
                      color: AppTheme.accentPurple, size: 22)
                else
                  const Icon(Icons.chevron_right,
                      color: AppTheme.textTertiary, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final bool highlight;
  const _Tag(this.label, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: highlight
            ? AppTheme.accentPurple.withOpacity(0.15)
            : AppTheme.surface2,
        borderRadius: BorderRadius.circular(4),
        border: highlight
            ? Border.all(
                color: AppTheme.accentPurple.withOpacity(0.4), width: 0.5)
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: highlight ? AppTheme.accentPurple : AppTheme.textSecondary,
          fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String search;
  final VoidCallback onClear;
  const _EmptyState({required this.search, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🔍', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 16),
            Text(
              search.isNotEmpty
                  ? 'No exercises matching "$search"'
                  : 'No exercises in this category',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            TextButton(
                onPressed: onClear,
                child: const Text('Clear filters')),
          ],
        ),
      ),
    );
  }
}

class _ExerciseItemSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      height: 72,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    );
  }
}

// ── Create Exercise Bottom Sheet ───────────────────────────────
class _CreateExerciseSheet extends ConsumerStatefulWidget {
  const _CreateExerciseSheet();

  @override
  ConsumerState<_CreateExerciseSheet> createState() =>
      _CreateExerciseSheetState();
}

class _CreateExerciseSheetState extends ConsumerState<_CreateExerciseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  String _category = 'Arms';
  String _primaryMuscle = 'Biceps';
  String _equipment = 'Dumbbell';

  static const _categories = [
    'Chest', 'Back', 'Legs', 'Shoulders', 'Arms', 'Core', 'Cardio',
  ];
  static const _equipment = [
    'Barbell', 'Dumbbell', 'Cable', 'Machine', 'Bodyweight', 'Resistance Band', 'Other',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      final api = ref.read(apiClientProvider);
      await api.dio.post('/exercises', data: {
        'name': _nameCtrl.text.trim(),
        'category': _category,
        'primaryMuscle': _primaryMuscle,
        'equipment': _equipment,
        'exerciseType': 'weight_reps',
      });
      ref.invalidate(_filteredExercisesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create: $e'),
            backgroundColor: AppTheme.accentRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('CREATE EXERCISE',
                style: TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 22,
                    letterSpacing: 1.5)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Exercise Name'),
              validator: (v) =>
                  v == null || v.isEmpty ? 'Name required' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              dropdownColor: AppTheme.surface2,
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _primaryMuscle,
              decoration: const InputDecoration(labelText: 'Primary Muscle'),
              onChanged: (v) => _primaryMuscle = v,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _equipment,
              decoration: const InputDecoration(labelText: 'Equipment'),
              dropdownColor: AppTheme.surface2,
              items: _equipment
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setState(() => _equipment = v!),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50)),
              child: const Text('CREATE EXERCISE'),
            ),
          ],
        ),
      ),
    );
  }
}

// needed imports
import '../../../../core/network/api_client.dart';
