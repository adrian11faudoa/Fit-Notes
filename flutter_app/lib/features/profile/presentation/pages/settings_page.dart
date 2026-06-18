// lib/features/profile/presentation/pages/settings_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/theme/app_theme.dart';

// ── Settings State ─────────────────────────────────────────────
class AppSettings {
  final bool useKg;
  final bool restTimerEnabled;
  final int defaultRestSecs;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool showPreviousSets;
  final bool autoStartRestTimer;

  const AppSettings({
    this.useKg = false,           // Default: lbs
    this.restTimerEnabled = true,
    this.defaultRestSecs = 90,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.showPreviousSets = true,
    this.autoStartRestTimer = true,
  });

  AppSettings copyWith({
    bool? useKg,
    bool? restTimerEnabled,
    int? defaultRestSecs,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? showPreviousSets,
    bool? autoStartRestTimer,
  }) =>
      AppSettings(
        useKg: useKg ?? this.useKg,
        restTimerEnabled: restTimerEnabled ?? this.restTimerEnabled,
        defaultRestSecs: defaultRestSecs ?? this.defaultRestSecs,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
        showPreviousSets: showPreviousSets ?? this.showPreviousSets,
        autoStartRestTimer: autoStartRestTimer ?? this.autoStartRestTimer,
      );
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier() : super(const AppSettings()) {
    _load();
  }

  static const _prefs = {
    'useKg': false,
    'restTimerEnabled': true,
    'defaultRestSecs': 90,
    'soundEnabled': true,
    'hapticsEnabled': true,
    'showPreviousSets': true,
    'autoStartRestTimer': true,
  };

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = AppSettings(
      useKg: prefs.getBool('useKg') ?? false,
      restTimerEnabled: prefs.getBool('restTimerEnabled') ?? true,
      defaultRestSecs: prefs.getInt('defaultRestSecs') ?? 90,
      soundEnabled: prefs.getBool('soundEnabled') ?? true,
      hapticsEnabled: prefs.getBool('hapticsEnabled') ?? true,
      showPreviousSets: prefs.getBool('showPreviousSets') ?? true,
      autoStartRestTimer: prefs.getBool('autoStartRestTimer') ?? true,
    );
  }

  Future<void> update(AppSettings newSettings) async {
    state = newSettings;
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setBool('useKg', newSettings.useKg),
      prefs.setBool('restTimerEnabled', newSettings.restTimerEnabled),
      prefs.setInt('defaultRestSecs', newSettings.defaultRestSecs),
      prefs.setBool('soundEnabled', newSettings.soundEnabled),
      prefs.setBool('hapticsEnabled', newSettings.hapticsEnabled),
      prefs.setBool('showPreviousSets', newSettings.showPreviousSets),
      prefs.setBool('autoStartRestTimer', newSettings.autoStartRestTimer),
    ]);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>(
  (ref) => SettingsNotifier(),
);

// ── Settings Page ──────────────────────────────────────────────
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        title: const Text('SETTINGS',
            style: TextStyle(fontFamily: 'BebasNeue', fontSize: 22, letterSpacing: 1.5)),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          // ── Units ─────────────────────────────────────────
          _SettingsSection(
            title: 'UNITS',
            children: [
              _ToggleRow(
                label: 'Weight Unit',
                subtitle: settings.useKg ? 'Kilograms (kg)' : 'Pounds (lbs)',
                value: settings.useKg,
                activeLabel: 'KG',
                inactiveLabel: 'LBS',
                onChanged: (v) =>
                    notifier.update(settings.copyWith(useKg: v)),
              ),
            ],
          ),

          // ── Workout ───────────────────────────────────────
          _SettingsSection(
            title: 'WORKOUT',
            children: [
              _SwitchRow(
                label: 'Rest Timer',
                subtitle: 'Auto-start after completing a set',
                value: settings.restTimerEnabled,
                onChanged: (v) =>
                    notifier.update(settings.copyWith(restTimerEnabled: v)),
              ),
              _SliderRow(
                label: 'Default Rest Time',
                value: settings.defaultRestSecs.toDouble(),
                min: 30,
                max: 300,
                divisions: 27,
                displayText: _formatSeconds(settings.defaultRestSecs),
                onChanged: (v) =>
                    notifier.update(settings.copyWith(defaultRestSecs: v.toInt())),
              ),
              _SwitchRow(
                label: 'Show Previous Sets',
                subtitle: 'Display last session\'s reps/weight',
                value: settings.showPreviousSets,
                onChanged: (v) =>
                    notifier.update(settings.copyWith(showPreviousSets: v)),
              ),
              _SwitchRow(
                label: 'Auto-Start Rest Timer',
                subtitle: 'Start automatically on set completion',
                value: settings.autoStartRestTimer,
                onChanged: (v) =>
                    notifier.update(settings.copyWith(autoStartRestTimer: v)),
              ),
            ],
          ),

          // ── Feedback ──────────────────────────────────────
          _SettingsSection(
            title: 'FEEDBACK',
            children: [
              _SwitchRow(
                label: 'Sound Effects',
                subtitle: 'Rest timer completion sound',
                value: settings.soundEnabled,
                onChanged: (v) =>
                    notifier.update(settings.copyWith(soundEnabled: v)),
              ),
              _SwitchRow(
                label: 'Haptic Feedback',
                subtitle: 'Vibration on set completion',
                value: settings.hapticsEnabled,
                onChanged: (v) =>
                    notifier.update(settings.copyWith(hapticsEnabled: v)),
              ),
            ],
          ),

          // ── Privacy ───────────────────────────────────────
          _SettingsSection(
            title: 'PRIVACY & DATA',
            children: [
              _TapRow(
                label: 'Privacy Policy',
                onTap: () {/* Launch URL */},
              ),
              _TapRow(
                label: 'Terms of Service',
                onTap: () {/* Launch URL */},
              ),
              _TapRow(
                label: 'Manage Ad Preferences',
                onTap: () {/* Show consent dialog */},
              ),
              _TapRow(
                label: 'Delete My Account',
                textColor: AppTheme.accentRed,
                onTap: () => _confirmDeleteAccount(context),
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'FitForge v1.0.0 · Built with ❤️ for lifters',
              style: TextStyle(fontSize: 11, color: AppTheme.textTertiary),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  String _formatSeconds(int secs) {
    if (secs < 60) return '${secs}s';
    final m = secs ~/ 60;
    final s = secs % 60;
    return s == 0 ? '${m}m' : '${m}m ${s}s';
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Delete Account?'),
        content: const Text(
          'This permanently deletes your account and all data. '
          'This action cannot be undone.',
          style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Delete',
                style: TextStyle(color: AppTheme.accentRed)),
          ),
        ],
      ),
    );
  }
}

// ── Settings Section ───────────────────────────────────────────
class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(title,
                style: const TextStyle(
                    fontSize: 10,
                    color: AppTheme.textTertiary,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600)),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppTheme.border, width: 0.5),
            ),
            child: Column(
              children: children.asMap().entries.map((e) {
                final isLast = e.key == children.length - 1;
                return Column(
                  children: [
                    e.value,
                    if (!isLast)
                      const Divider(
                          height: 0.5,
                          indent: 16,
                          endIndent: 16,
                          color: AppTheme.border),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary))
          : null,
      value: value,
      onChanged: onChanged,
      activeColor: AppTheme.accentPurple,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool value;
  final String activeLabel;
  final String inactiveLabel;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.activeLabel,
    required this.inactiveLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w500)),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 11, color: AppTheme.textSecondary)),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surface2,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                _ToggleBtn(
                    label: inactiveLabel,
                    isActive: !value,
                    onTap: () => onChanged(false)),
                _ToggleBtn(
                    label: activeLabel,
                    isActive: value,
                    onTap: () => onChanged(true)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleBtn extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ToggleBtn({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? AppTheme.accentPurple : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : AppTheme.textSecondary)),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String displayText;
  final ValueChanged<double> onChanged;

  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.displayText,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w500)),
              Text(displayText,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentPurple)),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            activeColor: AppTheme.accentPurple,
            inactiveColor: AppTheme.surface2,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _TapRow extends StatelessWidget {
  final String label;
  final Color? textColor;
  final VoidCallback onTap;

  const _TapRow({
    required this.label,
    this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: textColor ?? AppTheme.textPrimary)),
            Icon(Icons.chevron_right,
                size: 16,
                color: textColor ?? AppTheme.textTertiary),
          ],
        ),
      ),
    );
  }
}
