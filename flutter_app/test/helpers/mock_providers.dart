// test/helpers/mock_providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitforge/features/auth/domain/providers/auth_provider.dart';
import 'package:fitforge/core/network/api_client.dart';

// ── Mock Auth State ────────────────────────────────────────────
class MockAuthNotifier extends StateNotifier<AuthState>
    implements AuthNotifier {
  MockAuthNotifier() : super(const AuthState());

  @override
  Future<bool> login(String email, String password) async {
    state = AuthState(
      isAuthenticated: true,
      user: UserProfile(
        id: 'mock-user-id',
        email: email,
        displayName: 'Mock User',
      ),
    );
    return true;
  }

  @override
  Future<bool> register(String email, String password, String displayName) async {
    state = AuthState(
      isAuthenticated: true,
      user: UserProfile(
        id: 'mock-user-id',
        email: email,
        displayName: displayName,
      ),
    );
    return true;
  }

  @override
  Future<bool> loginWithGoogle() async => false;

  @override
  Future<bool> loginWithApple() async => false;

  @override
  Future<void> logout() async {
    state = const AuthState();
  }

  @override
  void updateUser(UserProfile user) {
    state = state.copyWith(user: user);
  }
}

// ── Mock API Client ────────────────────────────────────────────
class MockApiClient implements ApiClient {
  @override
  dynamic get dio => _MockDio();
}

class _MockDio {
  Future<_MockResponse> get(String path, {Map<String, dynamic>? queryParameters}) async {
    return _MockResponse(data: _mockData(path));
  }

  Future<_MockResponse> post(String path, {dynamic data}) async {
    return _MockResponse(data: _mockData(path));
  }

  Map<String, dynamic> _mockData(String path) {
    if (path.contains('summary')) {
      return {
        'totalWorkouts': 42,
        'totalVolumeKg': 18500.0,
        'avgSessionDurationMins': 58,
        'currentStreak': 7,
        'longestStreak': 21,
        'weeklyWorkouts': 4,
        'monthlyVolumeTrend': 12,
        'mostTrainedMuscle': 'Chest',
      };
    }
    if (path.contains('exercises')) {
      return {'exercises': [], 'total': 0};
    }
    return {};
  }
}

class _MockResponse {
  final dynamic data;
  const _MockResponse({required this.data});
}

// ── Provider overrides for tests ───────────────────────────────
final mockAuthOverrides = [
  authNotifierProvider.overrideWith((ref) => MockAuthNotifier()),
  apiClientProvider.overrideWithValue(MockApiClient() as ApiClient),
];
