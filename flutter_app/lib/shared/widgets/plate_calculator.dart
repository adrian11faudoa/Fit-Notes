// lib/shared/widgets/plate_calculator.dart
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Plate Calculator
/// Given a target weight (lbs or kg), shows which plates to load per side
class PlateCalculator extends StatefulWidget {
  final double barWeight;  // lbs or kg
  final bool useKg;

  const PlateCalculator({
    super.key,
    this.barWeight = 45,
    this.useKg = false,
  });

  @override
  State<PlateCalculator> createState() => _PlateCalculatorState();
}

class _PlateCalculatorState extends State<PlateCalculator> {
  final _targetCtrl = TextEditingController();
  List<PlateResult> _plates = [];
  double? _remainder;

  // Available plate weights in lbs
  static const _platesLbs = [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];
  // Available plate weights in kg
  static const _platesKg = [20.0, 15.0, 10.0, 5.0, 2.5, 1.25];

  @override
  void dispose() {
    _targetCtrl.dispose();
    super.dispose();
  }

  void _calculate() {
    final target = double.tryParse(_targetCtrl.text);
    if (target == null || target <= widget.barWeight) {
      setState(() { _plates = []; _remainder = null; });
      return;
    }

    final plates = widget.useKg ? _platesKg : _platesLbs;
    double remaining = (target - widget.barWeight) / 2;
    final result = <PlateResult>[];

    for (final plate in plates) {
      if (remaining >= plate) {
        final count = (remaining / plate).floor();
        result.add(PlateResult(weight: plate, count: count));
        remaining -= plate * count;
        remaining = double.parse(remaining.toStringAsFixed(4));
      }
    }

    setState(() {
      _plates = result;
      _remainder = remaining > 0.001 ? remaining : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.useKg ? 'kg' : 'lbs';
    final barLabel = '${widget.barWeight.toStringAsFixed(0)}$unit bar';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text('🏋️', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              const Text(
                'PLATE CALCULATOR',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: AppTheme.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                barLabel,
                style: const TextStyle(fontSize: 11, color: AppTheme.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Target weight input
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _targetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: 'Target weight ($unit)',
                    suffixText: unit,
                    isDense: true,
                  ),
                  onChanged: (_) => _calculate(),
                  onSubmitted: (_) => _calculate(),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: _calculate,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                child: const Text('CALC'),
              ),
            ],
          ),

          // Plates result
          if (_plates.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'PLATES PER SIDE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 10),

            // Visual barbell representation
            _BarbellVisual(plates: _plates, useKg: widget.useKg),

            const SizedBox(height: 12),

            // Plate list
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _plates.map((p) {
                final label = p.weight % 1 == 0
                    ? '${p.weight.toInt()}$unit'
                    : '${p.weight}$unit';
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _plateColor(p.weight, widget.useKg).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _plateColor(p.weight, widget.useKg).withOpacity(0.5),
                      width: 0.5,
                    ),
                  ),
                  child: Text(
                    '${p.count}× $label',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _plateColor(p.weight, widget.useKg),
                    ),
                  ),
                );
              }).toList(),
            ),

            if (_remainder != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '⚠ Cannot make exactly this weight (+${_remainder!.toStringAsFixed(2)}$unit remaining per side)',
                  style: const TextStyle(fontSize: 11, color: AppTheme.orange),
                ),
              ),
          ] else if (_targetCtrl.text.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              double.tryParse(_targetCtrl.text) != null &&
                      double.parse(_targetCtrl.text) <= widget.barWeight
                  ? 'Target must be greater than bar weight (${widget.barWeight}$unit)'
                  : 'Enter a weight above',
              style: const TextStyle(fontSize: 12, color: AppTheme.textTertiary),
            ),
          ],
        ],
      ),
    );
  }

  Color _plateColor(double weight, bool isKg) {
    if (isKg) {
      return switch (weight) {
        20.0 => const Color(0xFFFF4757),  // Red
        15.0 => const Color(0xFF3742FA),  // Blue
        10.0 => const Color(0xFFFFBE21),  // Yellow
        5.0  => const Color(0xFF2ED573),  // Green
        2.5  => const Color(0xFFFF6B81),  // Pink
        _    => AppTheme.textSecondary,
      };
    } else {
      return switch (weight) {
        45.0 => const Color(0xFF2B2B2B),  // Dark grey (iron)
        35.0 => const Color(0xFF3742FA),  // Blue
        25.0 => const Color(0xFF2ED573),  // Green
        10.0 => const Color(0xFFFFBE21),  // Yellow
        5.0  => const Color(0xFF747D8C),  // Grey
        2.5  => const Color(0xFFFF6B81),  // Pink
        _    => AppTheme.textSecondary,
      };
    }
  }
}

class PlateResult {
  final double weight;
  final int count;
  const PlateResult({required this.weight, required this.count});
}

// ── Visual barbell diagram ─────────────────────────────────────
class _BarbellVisual extends StatelessWidget {
  final List<PlateResult> plates;
  final bool useKg;

  const _BarbellVisual({required this.plates, required this.useKg});

  @override
  Widget build(BuildContext context) {
    // Expand plates list (repeat count times)
    final expanded = plates.expand((p) =>
        List.filled(p.count, p.weight)).toList();

    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: AppTheme.surface2,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Left collar
          Container(
            width: 8,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0xFF747D8C),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Left plates (reversed, largest on outside)
          ...expanded.reversed.map((w) => _Plate(weight: w, useKg: useKg)),
          // Bar
          Container(
            width: 40,
            height: 6,
            color: const Color(0xFF57606F),
          ),
          // Right plates
          ...expanded.map((w) => _Plate(weight: w, useKg: useKg)),
          // Right collar
          Container(
            width: 8,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0xFF747D8C),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _Plate extends StatelessWidget {
  final double weight;
  final bool useKg;

  const _Plate({required this.weight, required this.useKg});

  double get _heightFactor {
    if (useKg) {
      return switch (weight) {
        20.0 => 1.0,
        15.0 => 0.85,
        10.0 => 0.7,
        5.0  => 0.55,
        2.5  => 0.45,
        1.25 => 0.35,
        _    => 0.5,
      };
    } else {
      return switch (weight) {
        45.0 => 1.0,
        35.0 => 0.85,
        25.0 => 0.7,
        10.0 => 0.55,
        5.0  => 0.45,
        2.5  => 0.35,
        _    => 0.5,
      };
    }
  }

  Color get _color {
    if (useKg) {
      return switch (weight) {
        20.0 => const Color(0xFFFF4757),
        15.0 => const Color(0xFF3742FA),
        10.0 => const Color(0xFFFFBE21),
        5.0  => const Color(0xFF2ED573),
        _    => const Color(0xFFFF6B81),
      };
    } else {
      return switch (weight) {
        45.0 => const Color(0xFF2B2B2B),
        35.0 => const Color(0xFF3742FA),
        25.0 => const Color(0xFF2ED573),
        10.0 => const Color(0xFFFFBE21),
        5.0  => const Color(0xFF747D8C),
        _    => const Color(0xFFFF6B81),
      };
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 46 * _heightFactor,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: _color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

// ================================================================
// Plate Calculator as a bottom sheet
// ================================================================
void showPlateCalculator(BuildContext context, {required double targetWeight, bool useKg = false}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlateCalculator(
            barWeight: useKg ? 20.0 : 45.0,
            useKg: useKg,
          ),
          // Pre-fill with the set's weight
          if (targetWeight > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'For your current weight: ${useKg ? targetWeight.toStringAsFixed(1) : (targetWeight * 2.205).toStringAsFixed(0)} ${useKg ? 'kg' : 'lbs'}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    ),
  );
}
