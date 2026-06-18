// lib/features/auth/domain/providers/auth_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/network/api_client.dart';

part 'auth_provider.freezed.dart';

// ── Auth State ─────────────────────────────────────────────────
@freezed
class AuthState with _$AuthState {
  const factory AuthState({
    @Default(false) bool isAuthenticated,
    @Default(false) bool isLoading,
    UserProfile? user,
    String? error,
  }) = _AuthState;
}

@freezed
class UserProfile with _$UserProfile {
  const factory UserProfile({
    required String id,
    required String email,
    required String displayName,
    String? avatarUrl,
    @Default(false) bool isPremium,
    @Default('free') String subscriptionTier,
  }) = _UserProfile;

  factory UserProfile.fromJson(Map<String, dynamic> json) => _$UserProfileFromJson(json);
}

// ── Auth Notifier ──────────────────────────────────────────────
class AuthNotifier extends StateNotifier<AuthState> {
  final ApiClient _api;
  final GoogleSignIn _googleSignIn;

  AuthNotifier(this._api)
      : _googleSignIn = GoogleSignIn(scopes: ['email', 'profile']),
        super(const AuthState()) {
    _checkExistingSession();
  }

  Future<void> _checkExistingSession() async {
    state = state.copyWith(isLoading: true);
    try {
      final token = await TokenStorage.getAccessToken();
      if (token == null) {
        state = const AuthState();
        return;
      }
      // Fetch user profile to validate token
      final response = await _api.dio.get('/users/me');
      final user = UserProfile.fromJson(response.data as Map<String, dynamic>);
      state = AuthState(isAuthenticated: true, user: user);
    } catch (_) {
      await TokenStorage.clear();
      state = const AuthState();
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  // ── Email/Password ───────────────────────────────────────────
  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final deviceId = await TokenStorage.getOrCreateDeviceId();
      final response = await _api.dio.post('/auth/login', data: {
        'email': email,
        'password': password,
        'deviceId': deviceId,
      });
      return _handleAuthResponse(response.data as Map<String, dynamic>);
    } on Exception catch (e) {
      state = state.copyWith(error: _errorMessage(e), isLoading: false);
      return false;
    }
  }

  Future<bool> register(String email, String password, String displayName) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final deviceId = await TokenStorage.getOrCreateDeviceId();
      final response = await _api.dio.post('/auth/register', data: {
        'email': email,
        'password': password,
        'displayName': displayName,
        'deviceId': deviceId,
      });
      return _handleAuthResponse(response.data as Map<String, dynamic>);
    } on Exception catch (e) {
      state = state.copyWith(error: _errorMessage(e), isLoading: false);
      return false;
    }
  }

  // ── Google Sign-In ───────────────────────────────────────────
  Future<bool> loginWithGoogle() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        state = state.copyWith(isLoading: false);
        return false;
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null) throw Exception('No ID token from Google');

      final deviceId = await TokenStorage.getOrCreateDeviceId();
      final response = await _api.dio.post('/auth/google', data: {
        'idToken': idToken,
        'deviceId': deviceId,
      });
      return _handleAuthResponse(response.data as Map<String, dynamic>);
    } on Exception catch (e) {
      state = state.copyWith(error: _errorMessage(e), isLoading: false);
      return false;
    }
  }

  // ── Apple Sign-In ────────────────────────────────────────────
  Future<bool> loginWithApple() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      final deviceId = await TokenStorage.getOrCreateDeviceId();
      final response = await _api.dio.post('/auth/apple', data: {
        'identityToken': credential.identityToken,
        'authorizationCode': credential.authorizationCode,
        'firstName': credential.givenName,
        'lastName': credential.familyName,
        'deviceId': deviceId,
      });
      return _handleAuthResponse(response.data as Map<String, dynamic>);
    } on Exception catch (e) {
      state = state.copyWith(error: _errorMessage(e), isLoading: false);
      return false;
    }
  }

  // ── Logout ───────────────────────────────────────────────────
  Future<void> logout() async {
    try {
      await _api.dio.post('/auth/logout');
      await _googleSignIn.signOut();
    } catch (_) {}
    await TokenStorage.clear();
    state = const AuthState();
  }

  // ── Update profile locally ───────────────────────────────────
  void updateUser(UserProfile user) {
    state = state.copyWith(user: user);
  }

  // ── Helpers ──────────────────────────────────────────────────
  Future<bool> _handleAuthResponse(Map<String, dynamic> data) async {
    await TokenStorage.saveTokens(
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
    );
    final user = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    state = AuthState(isAuthenticated: true, user: user);
    return true;
  }

  String _errorMessage(Exception e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('401') || msg.contains('credentials')) {
      return 'Invalid email or password';
    }
    if (msg.contains('409') || msg.contains('already')) {
      return 'Email already registered';
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return 'No internet connection';
    }
    return 'Something went wrong. Please try again.';
  }
}

// ── Providers ─────────────────────────────────────────────────
final authNotifierProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(apiClientProvider));
});

final authStateProvider = Provider<AuthState>((ref) {
  return ref.watch(authNotifierProvider);
});

final currentUserProvider = Provider<UserProfile?>((ref) {
  return ref.watch(authStateProvider).user;
});
