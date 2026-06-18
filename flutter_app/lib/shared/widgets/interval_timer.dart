// lib/shared/widgets/interval_timer.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';

enum IntervalPhase { work, rest, warmup, done }

class IntervalConfig {
  final int warmupSecs;
  final int workSecs;
  final int restSecs;
  final int rounds;

  const IntervalConfig({
    this.warmupSecs = 10,
    this.workSecs = 20,
    this.restSecs = 10,
    this.rounds = 8,
  });

  int get totalSecs =>
      warmupSecs + (workSecs + restSecs) * rounds;
}

// ── Interval Timer Page ────────────────────────────────────────
class IntervalTimerPage extends StatefulWidget {
  const IntervalTimerPage({super.key});

  @override
  State<IntervalTimerPage> createState() => _IntervalTimerPageState();
}

class _IntervalTimerPageState extends State<IntervalTimerPage>
    with SingleTickerProviderStateMixin {
  // Config
  IntervalConfig _config = const IntervalConfig();

  // State
  IntervalPhase _phase = IntervalPhase.warmup;
  int _currentRound = 1;
  int _remainingSecs = 10;
  bool _running = false;
  bool _started = false;

  Timer? _timer;
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _remainingSecs = _config.warmupSecs;
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      _running = true;
      _started = true;
      _phase = IntervalPhase.warmup;
      _currentRound = 1;
      _remainingSecs = _config.warmupSecs;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _running = false);
  }

  void _resume() {
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _started = false;
      _phase = IntervalPhase.warmup;
      _currentRound = 1;
      _remainingSecs = _config.warmupSecs;
    });
  }

  void _tick() {
    if (_remainingSecs > 1) {
      setState(() => _remainingSecs--);
      if (_remainingSecs <= 3) {
        HapticFeedback.lightImpact();
      }
      return;
    }

    // Phase transition
    HapticFeedback.heavyImpact();
    _advancePhase();
  }

  void _advancePhase() {
    switch (_phase) {
      case IntervalPhase.warmup:
        setState(() {
          _phase = IntervalPhase.work;
          _remainingSecs = _config.workSecs;
        });
        break;

      case IntervalPhase.work:
        setState(() {
          _phase = IntervalPhase.rest;
          _remainingSecs = _config.restSecs;
        });
        break;

      case IntervalPhase.rest:
        if (_currentRound >= _config.rounds) {
          _timer?.cancel();
          setState(() {
            _phase = IntervalPhase.done;
            _running = false;
          });
          HapticFeedback.heavyImpact();
          HapticFeedback.heavyImpact();
        } else {
          setState(() {
            _currentRound++;
            _phase = IntervalPhase.work;
            _remainingSecs = _config.workSecs;
          });
        }
        break;

      case IntervalPhase.done:
        break;
    }
  }

  Color get _phaseColor => switch (_phase) {
        IntervalPhase.work    => AppTheme.accentRed,
        IntervalPhase.rest    => AppTheme.green,
        IntervalPhase.warmup  => AppTheme.orange,
        IntervalPhase.done    => AppTheme.accent,
      };

  String get _phaseLabel => switch (_phase) {
        IntervalPhase.work    => 'WORK',
        IntervalPhase.rest    => 'REST',
        IntervalPhase.warmup  => 'GET READY',
        IntervalPhase.done    => 'DONE!',
      };

  String get _phaseEmoji => switch (_phase) {
        IntervalPhase.work    => '💪',
        IntervalPhase.rest    => '😮‍💨',
        IntervalPhase.warmup  => '🔥',
        IntervalPhase.done    => '🏆',
      };

  String get _timerText {
    final m = _remainingSecs ~/ 60;
    final s = _remainingSecs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text('INTERVAL TIMER',
            style: TextStyle(
                fontFamily: 'BebasNeue', fontSize: 22, letterSpacing: 1.5)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // ── Config (only before start) ─────────────────────
          if (!_started)
            _ConfigPanel(
              config: _config,
              onChanged: (c) => setState(() {
                _config = c;
                _remainingSecs = c.warmupSecs;
              }),
            ),

          // ── Timer display ──────────────────────────────────
          Expanded(
            child: _phase == IntervalPhase.done
                ? _DoneDisplay(rounds: _config.rounds)
                : _TimerDisplay(
                    phaseLabel: _phaseLabel,
                    phaseEmoji: _phaseEmoji,
                    phaseColor: _phaseColor,
                    timerText: _timerText,
                    currentRound: _currentRound,
                    totalRounds: _config.rounds,
                    progress: _phaseProgress(),
                    pulseAnim: _pulseAnim,
                    running: _running,
                  ),
          ),

          // ── Controls ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_started)
                  IconButton(
                    icon: const Icon(Icons.replay, size: 28),
                    color: AppTheme.textSecondary,
                    onPressed: _reset,
                  ),
                const SizedBox(width: 16),
                GestureDetector(
                  onTap: !_started
                      ? _start
                      : _running
                          ? _pause
                          : _resume,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: _phaseColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _phaseColor.withOpacity(0.3),
                          blurRadius: 20,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Icon(
                      !_started
                          ? Icons.play_arrow_rounded
                          : _running
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                if (_started)
                  IconButton(
                    icon: const Icon(Icons.skip_next, size: 28),
                    color: AppTheme.textSecondary,
                    onPressed: _advancePhase,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  double _phaseProgress() {
    final total = switch (_phase) {
      IntervalPhase.warmup => _config.warmupSecs,
      IntervalPhase.work   => _config.workSecs,
      IntervalPhase.rest   => _config.restSecs,
      IntervalPhase.done   => 1,
    };
    return 1 - _remainingSecs / total;
  }
}

// ── Timer Display ──────────────────────────────────────────────
class _TimerDisplay extends StatelessWidget {
  final String phaseLabel;
  final String phaseEmoji;
  final Color phaseColor;
  final String timerText;
  final int currentRound;
  final int totalRounds;
  final double progress;
  final Animation<double> pulseAnim;
  final bool running;

  const _TimerDisplay({
    required this.phaseLabel,
    required this.phaseEmoji,
    required this.phaseColor,
    required this.timerText,
    required this.currentRound,
    required this.totalRounds,
    required this.progress,
    required this.pulseAnim,
    required this.running,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Round indicator
        Text(
          'ROUND $currentRound / $totalRounds',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 8),

        // Round dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(totalRounds, (i) => Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < currentRound
                  ? phaseColor
                  : AppTheme.surface2,
            ),
          )),
        ),
        const SizedBox(height: 40),

        // Phase label
        Text(phaseEmoji, style: const TextStyle(fontSize: 56)),
        const SizedBox(height: 12),
        Text(
          phaseLabel,
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 36,
            letterSpacing: 3,
            color: phaseColor,
          ),
        ),
        const SizedBox(height: 24),

        // Timer
        ScaleTransition(
          scale: running ? pulseAnim : const AlwaysStoppedAnimation(1.0),
          child: Text(
            timerText,
            style: TextStyle(
              fontFamily: 'BebasNeue',
              fontSize: 88,
              letterSpacing: 4,
              color: phaseColor,
              height: 1,
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Progress bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: phaseColor.withOpacity(0.15),
              valueColor: AlwaysStoppedAnimation<Color>(phaseColor),
              minHeight: 6,
            ),
          ),
        ),
      ],
    );
  }
}

class _DoneDisplay extends StatelessWidget {
  final int rounds;
  const _DoneDisplay({required this.rounds});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 72)),
        const SizedBox(height: 16),
        const Text(
          'WORKOUT DONE!',
          style: TextStyle(
              fontFamily: 'BebasNeue',
              fontSize: 40,
              letterSpacing: 2,
              color: AppTheme.accent),
        ),
        const SizedBox(height: 8),
        Text(
          '$rounds rounds completed',
          style: const TextStyle(fontSize: 16, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

// ── Config Panel ───────────────────────────────────────────────
class _ConfigPanel extends StatelessWidget {
  final IntervalConfig config;
  final ValueChanged<IntervalConfig> onChanged;

  const _ConfigPanel({required this.config, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        children: [
          const Text('CONFIGURE',
              style: TextStyle(fontSize: 11, letterSpacing: 1, color: AppTheme.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ConfigItem(
                  label: 'WORK',
                  value: config.workSecs,
                  color: AppTheme.accentRed,
                  onIncrement: () => onChanged(IntervalConfig(
                    warmupSecs: config.warmupSecs,
                    workSecs: config.workSecs + 5,
                    restSecs: config.restSecs,
                    rounds: config.rounds,
                  )),
                  onDecrement: () => config.workSecs > 5
                      ? onChanged(IntervalConfig(
                          warmupSecs: config.warmupSecs,
                          workSecs: config.workSecs - 5,
                          restSecs: config.restSecs,
                          rounds: config.rounds,
                        ))
                      : null,
                ),
              ),
              Expanded(
                child: _ConfigItem(
                  label: 'REST',
                  value: config.restSecs,
                  color: AppTheme.green,
                  onIncrement: () => onChanged(IntervalConfig(
                    warmupSecs: config.warmupSecs,
                    workSecs: config.workSecs,
                    restSecs: config.restSecs + 5,
                    rounds: config.rounds,
                  )),
                  onDecrement: () => config.restSecs > 5
                      ? onChanged(IntervalConfig(
                          warmupSecs: config.warmupSecs,
                          workSecs: config.workSecs,
                          restSecs: config.restSecs - 5,
                          rounds: config.rounds,
                        ))
                      : null,
                ),
              ),
              Expanded(
                child: _ConfigItem(
                  label: 'ROUNDS',
                  value: config.rounds,
                  color: AppTheme.accentPurple,
                  isCount: true,
                  onIncrement: () => onChanged(IntervalConfig(
                    warmupSecs: config.warmupSecs,
                    workSecs: config.workSecs,
                    restSecs: config.restSecs,
                    rounds: config.rounds + 1,
                  )),
                  onDecrement: () => config.rounds > 1
                      ? onChanged(IntervalConfig(
                          warmupSecs: config.warmupSecs,
                          workSecs: config.workSecs,
                          restSecs: config.restSecs,
                          rounds: config.rounds - 1,
                        ))
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfigItem extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final bool isCount;
  final VoidCallback onIncrement;
  final VoidCallback? onDecrement;

  const _ConfigItem({
    required this.label,
    required this.value,
    required this.color,
    this.isCount = false,
    required this.onIncrement,
    this.onDecrement,
  });

  String get _displayValue {
    if (isCount) return '$value';
    final m = value ~/ 60;
    final s = value % 60;
    return m > 0 ? '${m}:${s.toString().padLeft(2, '0')}' : '${s}s';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 9, color: color, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 6),
        IconButton(
          icon: const Icon(Icons.add, size: 18),
          color: color,
          onPressed: onIncrement,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        Text(
          _displayValue,
          style: TextStyle(
              fontFamily: 'BebasNeue', fontSize: 24, color: color, letterSpacing: 1),
        ),
        IconButton(
          icon: const Icon(Icons.remove, size: 18),
          color: onDecrement != null ? color : AppTheme.textTertiary,
          onPressed: onDecrement,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }
}
