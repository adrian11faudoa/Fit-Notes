// lib/features/profile/presentation/pages/personal_records_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../analytics/presentation/providers/analytics_provider.dart';

class PersonalRecordsPage extends ConsumerStatefulWidget {
  const PersonalRecordsPage({super.key});

  @override
  ConsumerState<PersonalRecordsPage> createState() =>
      _PersonalRecordsPageState();
}

class _PersonalRecordsPageState
    extends ConsumerState<PersonalRecordsPage> {
  String _filterType = 'All';
  static const _types = ['All', 'max_weight', 'max_1rm', 'max_reps'];

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(analyticsRecordsProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text(
          'PERSONAL RECORDS',
          style: TextStyle(
              fontFamily: 'BebasNeue', fontSize: 20, letterSpacing: 1.5),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Filter chips
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 8),
              itemCount: _types.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final t = _types[i];
                final isActive = t == _filterType;
                return GestureDetector(
                  onTap: () => setState(() => _filterType = t),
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
                      _typeLabel(t),
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isActive
                              ? Colors.white
                              : AppTheme.textSecondary),
                    ),
                  ),
                );
              },
            ),
          ),

          // Records list
          Expanded(
            child: records.when(
              data: (list) {
                final filtered = _filterType == 'All'
                    ? list
                    : list
                        .where((r) => r.recordType == _filterType)
                        .toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🏆',
                            style: TextStyle(fontSize: 48)),
                        const SizedBox(height: 12),
                        Text(
                          _filterType == 'All'
                              ? 'No PRs yet. Start lifting!'
                              : 'No ${_typeLabel(_filterType)} PRs yet.',
                          style: const TextStyle(
                              color: AppTheme.textTertiary,
                              fontSize: 14),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final pr = filtered[i];
                    return _PRCard(pr: pr);
                  },
                );
              },
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: AppTheme.accent)),
              error: (e, _) => Center(
                  child: Text('Error: $e',
                      style: const TextStyle(
                          color: AppTheme.accentRed))),
            ),
          ),
        ],
      ),
    );
  }

  String _typeLabel(String type) => switch (type) {
        'max_weight' => 'Max Weight',
        'max_1rm'    => 'Est. 1RM',
        'max_reps'   => 'Max Reps',
        _            => 'All',
      };
}

class _PRCard extends StatelessWidget {
  final PRRecord pr;
  const _PRCard({required this.pr});

  Color get _typeColor => switch (pr.recordType) {
        'max_weight' => AppTheme.accentPurple,
        'max_1rm'    => AppTheme.accent,
        'max_reps'   => AppTheme.green,
        _            => AppTheme.textSecondary,
      };

  String get _typeIcon => switch (pr.recordType) {
        'max_weight' => '🏋️',
        'max_1rm'    => '⚡',
        'max_reps'   => '🔁',
        _            => '🏆',
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Row(
        children: [
          // Trophy icon with type color ring
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _typeColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: _typeColor.withOpacity(0.3), width: 0.5),
            ),
            child: Center(
              child: Text(_typeIcon,
                  style: const TextStyle(fontSize: 22)),
            ),
          ),
          const SizedBox(width: 14),

          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pr.exerciseName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: _typeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _typeLabel(pr.recordType),
                    style: TextStyle(
                        fontSize: 10,
                        color: _typeColor,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3),
                  ),
                ),
              ],
            ),
          ),

          // Value + date
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                pr.valueFormatted,
                style: TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 26,
                  letterSpacing: 0.5,
                  color: _typeColor,
                ),
              ),
              Text(
                pr.dateFormatted,
                style: const TextStyle(
                    fontSize: 10, color: AppTheme.textTertiary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _typeLabel(String type) => switch (type) {
        'max_weight' => 'MAX WEIGHT',
        'max_1rm'    => 'EST. 1 REP MAX',
        'max_reps'   => 'MAX REPS',
        'max_volume' => 'MAX VOLUME',
        _            => type.toUpperCase(),
      };
}
