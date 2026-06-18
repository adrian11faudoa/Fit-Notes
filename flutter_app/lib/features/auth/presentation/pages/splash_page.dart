// lib/features/auth/presentation/pages/splash_page.dart
import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppTheme.bg,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('🏋️', style: TextStyle(fontSize: 72)),
            SizedBox(height: 16),
            Text(
              'FITFORGE',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 52,
                letterSpacing: 6,
                color: AppTheme.accent,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Your gym. Your records.',
              style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                  letterSpacing: 0.5),
            ),
            SizedBox(height: 48),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                color: AppTheme.accent,
                strokeWidth: 2.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
