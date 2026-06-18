// lib/features/exercises/domain/entities/exercise.dart

class Exercise {
  final String id;
  final String? userId;
  final String name;
  final String category;
  final String primaryMuscle;
  final List<String> secondaryMuscles;
  final String? equipment;
  final String exerciseType;
  final String? instructions;
  final String? imageUrl;
  final bool isCustom;

  const Exercise({
    required this.id,
    this.userId,
    required this.name,
    required this.category,
    required this.primaryMuscle,
    this.secondaryMuscles = const [],
    this.equipment,
    this.exerciseType = 'weight_reps',
    this.instructions,
    this.imageUrl,
    this.isCustom = false,
  });

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
        id: json['id'] as String,
        userId: json['userId'] as String?,
        name: json['name'] as String,
        category: json['category'] as String,
        primaryMuscle: json['primaryMuscle'] as String,
        secondaryMuscles: (json['secondaryMuscles'] as List?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        equipment: json['equipment'] as String?,
        exerciseType: json['exerciseType'] as String? ?? 'weight_reps',
        instructions: json['instructions'] as String?,
        imageUrl: json['imageUrl'] as String?,
        isCustom: json['isCustom'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'primaryMuscle': primaryMuscle,
        'secondaryMuscles': secondaryMuscles,
        'equipment': equipment,
        'exerciseType': exerciseType,
        'isCustom': isCustom,
      };

  // Whether this exercise tracks distance (running, cycling)
  bool get isCardio => exerciseType == 'cardio' || exerciseType == 'distance';

  // Whether this exercise is timed (plank, etc)
  bool get isTimed => exerciseType == 'duration';

  // Whether this tracks reps + weight
  bool get isWeighted => exerciseType == 'weight_reps';

  // Whether bodyweight (pull-ups, dips)
  bool get isBodyweight => exerciseType == 'bodyweight_reps';
}

// ================================================================
// Exercise provider
// ================================================================
// lib/features/exercises/domain/providers/exercises_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';

final exercisesProvider = FutureProvider.family
    .autoDispose<List<Exercise>, ExerciseQuery>((ref, query) async {
  final api = ref.watch(apiClientProvider);
  final response = await api.dio.get('/exercises', queryParameters: {
    if (query.search != null) 'search': query.search,
    if (query.category != null) 'category': query.category,
    if (query.muscle != null) 'muscle': query.muscle,
    'limit': query.limit,
    'offset': query.offset,
  });
  return (response.data['exercises'] as List)
      .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
      .toList();
});

class ExerciseQuery {
  final String? search;
  final String? category;
  final String? muscle;
  final int limit;
  final int offset;

  const ExerciseQuery({
    this.search,
    this.category,
    this.muscle,
    this.limit = 50,
    this.offset = 0,
  });

  @override
  bool operator ==(Object other) =>
      other is ExerciseQuery &&
      other.search == search &&
      other.category == category &&
      other.muscle == muscle &&
      other.limit == limit &&
      other.offset == offset;

  @override
  int get hashCode =>
      Object.hash(search, category, muscle, limit, offset);
}
