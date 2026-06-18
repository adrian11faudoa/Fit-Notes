// lib/features/profile/presentation/pages/measurements_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';

// ── Measurement model ──────────────────────────────────────────
class BodyMeasurement {
  final String id;
  final double? weightKg;
  final double? bodyFatPct;
  final DateTime measuredAt;

  const BodyMeasurement({
    required this.id,
    this.weightKg,
    this.bodyFatPct,
    required this.measuredAt,
  });

  factory BodyMeasurement.fromJson(Map<String, dynamic> j) =>
      BodyMeasurement(
        id: j['id'] as String,
        weightKg: (j['weightKg'] as num?)?.toDouble(),
        bodyFatPct: (j['bodyFatPct'] as num?)?.toDouble(),
        measuredAt: DateTime.parse(j['measuredAt'] as String),
      );

  double? get weightLbs =>
      weightKg != null ? weightKg! * 2.205 : null;
}

// ── Provider ───────────────────────────────────────────────────
final _measurementsProvider =
    FutureProvider.autoDispose<List<BodyMeasurement>>((ref) async {
  final api = ref.watch(apiClientProvider);
  try {
    final res = await api.dio.get('/users/measurements');
    return (res.data as List)
        .map((e) => BodyMeasurement.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return [];
  }
});

// ── Page ───────────────────────────────────────────────────────
class MeasurementsPage extends ConsumerStatefulWidget {
  const MeasurementsPage({super.key});

  @override
  ConsumerState<MeasurementsPage> createState() =>
      _MeasurementsPageState();
}

class _MeasurementsPageState extends ConsumerState<MeasurementsPage> {
  final _weightCtrl = TextEditingController();
  final _bfCtrl = TextEditingController();
  final _waistCtrl = TextEditingController();
  bool _saving = false;
  bool _useKg = false;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _bfCtrl.dispose();
    _waistCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_weightCtrl.text.isEmpty && _bfCtrl.text.isEmpty) return;

    setState(() => _saving = true);
    try {
      final weightRaw = double.tryParse(_weightCtrl.text);
      final weightKg = weightRaw != null
          ? (_useKg ? weightRaw : weightRaw / 2.205)
          : null;

      final api = ref.read(apiClientProvider);
      await api.dio.post('/users/measurements', data: {
        if (weightKg != null) 'weightKg': weightKg,
        if (_bfCtrl.text.isNotEmpty) 'bodyFatPct': double.tryParse(_bfCtrl.text),
        if (_waistCtrl.text.isNotEmpty)
          'waistCm': double.tryParse(_waistCtrl.text),
        'measuredAt': DateTime.now().toIso8601String(),
      });

      ref.invalidate(_measurementsProvider);
      _weightCtrl.clear();
      _bfCtrl.clear();
      _waistCtrl.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('✅ Measurements saved!'),
              backgroundColor: AppTheme.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'),
              backgroundColor: AppTheme.accentRed),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final measurements = ref.watch(_measurementsProvider);
    final unit = _useKg ? 'kg' : 'lbs';

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text(
          'BODY MEASUREMENTS',
          style: TextStyle(
              fontFamily: 'BebasNeue', fontSize: 20, letterSpacing: 1.5),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () => setState(() => _useKg = !_useKg),
            child: Text(
              _useKg ? 'KG' : 'LBS',
              style: const TextStyle(
                  color: AppTheme.accentPurple, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ── Log Form ─────────────────────────────────────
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
                const Text(
                  'LOG TODAY',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                      color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Weight ($unit)',
                          suffixText: unit,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _bfCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Body Fat %',
                          suffixText: '%',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _waistCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Waist (cm) — optional',
                    suffixText: 'cm',
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46)),
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              color: AppTheme.bg, strokeWidth: 2))
                      : const Text('SAVE'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ── Weight chart ──────────────────────────────────
          measurements.when(
            data: (list) {
              if (list.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No measurements yet.\nLog your first entry above!',
                      style: TextStyle(
                          color: AppTheme.textTertiary, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'WEIGHT TREND',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  _WeightChart(measurements: list, useKg: _useKg),
                  const SizedBox(height: 20),
                  const Text(
                    'HISTORY',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  ...list.map((m) => _MeasurementRow(
                      measurement: m, useKg: _useKg)),
                ],
              );
            },
            loading: () => const Center(
                child: CircularProgressIndicator(color: AppTheme.accent)),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _WeightChart extends StatelessWidget {
  final List<BodyMeasurement> measurements;
  final bool useKg;

  const _WeightChart({required this.measurements, required this.useKg});

  @override
  Widget build(BuildContext context) {
    final withWeight = measurements
        .where((m) => m.weightKg != null)
        .toList()
        ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));

    if (withWeight.length < 2) {
      return const SizedBox.shrink();
    }

    final spots = withWeight.asMap().entries.map((e) {
      final w = useKg ? e.value.weightKg! : e.value.weightKg! * 2.205;
      return FlSpot(e.key.toDouble(), w);
    }).toList();

    final vals = spots.map((s) => s.y);
    final minY = vals.reduce((a, b) => a < b ? a : b) - 2;
    final maxY = vals.reduce((a, b) => a > b ? a : b) + 2;

    return Container(
      height: 160,
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: AppTheme.accentPurple,
              barWidth: 2.5,
              dotData: FlDotData(
                show: true,
                getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 3,
                  color: AppTheme.accentPurple,
                  strokeWidth: 0,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppTheme.accentPurple.withOpacity(0.25),
                    AppTheme.accentPurple.withOpacity(0),
                  ],
                ),
              ),
            ),
          ],
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 20,
                getTitlesWidget: (val, _) {
                  final idx = val.toInt();
                  if (idx < 0 || idx >= withWeight.length) {
                    return const SizedBox.shrink();
                  }
                  final d = withWeight[idx].measuredAt;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${d.day}/${d.month}',
                        style: const TextStyle(
                            fontSize: 9, color: AppTheme.textTertiary)),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                getTitlesWidget: (val, _) => Text(
                  val.toStringAsFixed(0),
                  style: const TextStyle(
                      fontSize: 9, color: AppTheme.textTertiary),
                ),
              ),
            ),
            topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                const FlLine(color: AppTheme.border, strokeWidth: 0.5),
          ),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }
}

class _MeasurementRow extends StatelessWidget {
  final BodyMeasurement measurement;
  final bool useKg;

  const _MeasurementRow(
      {required this.measurement, required this.useKg});

  @override
  Widget build(BuildContext context) {
    final weight = measurement.weightKg != null
        ? useKg
            ? '${measurement.weightKg!.toStringAsFixed(1)} kg'
            : '${measurement.weightLbs!.toStringAsFixed(1)} lbs'
        : null;
    final bf = measurement.bodyFatPct != null
        ? '${measurement.bodyFatPct!.toStringAsFixed(1)}% BF'
        : null;
    final d = measurement.measuredAt;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Row(
        children: [
          const Text('📏', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              [if (weight != null) weight, if (bf != null) bf]
                  .join('  ·  '),
              style: const TextStyle(
                  fontWeight: FontWeight.w500, fontSize: 14),
            ),
          ),
          Text(
            '${d.day}/${d.month}/${d.year}',
            style: const TextStyle(
                fontSize: 11, color: AppTheme.textTertiary),
          ),
        ],
      ),
    );
  }
}
