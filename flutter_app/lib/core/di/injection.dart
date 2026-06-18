// lib/core/di/injection.dart
// Dependency injection setup for FitForge
// Using Riverpod — providers are declared at feature level.
// This file re-exports the core providers for convenience.

export '../network/api_client.dart' show apiClientProvider, TokenStorage;
export '../storage/database.dart' show AppDatabase;
export '../sync/sync_service.dart' show syncProvider, syncStatusProvider;
