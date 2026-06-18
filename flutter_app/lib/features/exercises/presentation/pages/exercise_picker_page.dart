// lib/features/exercises/presentation/pages/exercise_picker_page.dart
// Wrapper that opens the library in selection mode for the active workout

import 'package:flutter/material.dart';
import 'exercise_library_page.dart';

class ExercisePickerPage extends StatelessWidget {
  const ExercisePickerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: ExerciseLibraryPage(selectionMode: true),
    );
  }
}
