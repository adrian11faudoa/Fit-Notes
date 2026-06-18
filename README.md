# 🏋️ FitForge — Gym Workout Tracker

> A production-ready, offline-first gym tracking app inspired by FitNotes, Strong, and Hevy.
> Fast. Clean. Monetizable. Ready for Google Play & App Store.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Mobile Frontend | Flutter 3.x (Dart) |
| State Management | Riverpod 2.x |
| Local Database | SQLite via `drift` |
| Cloud Backend | NestJS (Node.js) |
| Cloud Database | PostgreSQL 15 |
| Auth | JWT + Google/Apple Sign-In |
| Charts | fl_chart |
| Ads | Google AdMob |
| Subscriptions | RevenueCat |
| Cloud Sync | REST API + WebSockets |
| Containerization | Docker + Docker Compose |
| CI/CD | GitHub Actions |

---

## Project Structure

```
fitforge/
├── flutter_app/              # Flutter mobile application
│   ├── lib/
│   │   ├── core/             # DI, error handling, network, storage, theme
│   │   ├── features/         # Feature-first modular architecture
│   │   │   ├── auth/
│   │   │   ├── dashboard/
│   │   │   ├── workout/
│   │   │   ├── exercises/
│   │   │   ├── analytics/
│   │   │   ├── profile/
│   │   │   └── subscription/
│   │   └── shared/           # Widgets, models, constants
│   ├── test/
│   └── pubspec.yaml
├── backend/                  # NestJS REST API
│   ├── src/
│   │   ├── auth/
│   │   ├── workouts/
│   │   ├── exercises/
│   │   ├── analytics/
│   │   ├── subscriptions/
│   │   └── users/
│   ├── migrations/
│   └── docker/
├── docs/                     # API docs, architecture diagrams
└── docker-compose.yml
```

---

## Quick Start

### Prerequisites
- Flutter 3.16+
- Node.js 20+
- Docker & Docker Compose
- PostgreSQL 15 (or use Docker)

### 1. Clone & Setup

```bash
git clone https://github.com/yourorg/fitforge.git
cd fitforge
```

### 2. Backend (Docker)

```bash
docker-compose up -d
```

Backend API runs at `http://localhost:3000`
API docs (Swagger) at `http://localhost:3000/api`

### 3. Flutter App

```bash
cd flutter_app
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
flutter run
```

### 4. Environment Variables

```bash
# Backend — copy and fill in
cp backend/.env.example backend/.env

# Flutter — fill in lib/core/config/env.dart
```

---

## Architecture: Clean Architecture + Feature-First

```
Feature (e.g., workout)
├── data/
│   ├── datasources/   # local (SQLite) + remote (API)
│   ├── models/        # JSON serializable DTOs
│   └── repositories/  # implements domain interfaces
├── domain/
│   ├── entities/      # pure Dart business objects
│   ├── repositories/  # abstract interfaces
│   └── usecases/      # single-responsibility use cases
└── presentation/
    ├── pages/         # screens
    ├── widgets/       # feature-specific widgets
    └── providers/     # Riverpod providers
```

---

## Monetization Strategy

### Ad Placement (AdMob)
| Placement | Ad Type | Trigger |
|---|---|---|
| Dashboard bottom | Banner | Always (free users) |
| History page | Native | Between workout cards |
| After workout | Interstitial | On workout completion |
| Locked analytics | Rewarded | To unlock AI insights |

**Rules — never break UX:**
- Zero ads during active workout session
- Zero ads during set logging
- Max 1 interstitial per 30 minutes
- Rewarded ads are always opt-in

### Premium Tiers (RevenueCat)

| Feature | Free | Pro Monthly $4.99 | Pro Yearly $34.99 | Lifetime $79.99 |
|---|---|---|---|---|
| Workout tracking | ✅ | ✅ | ✅ | ✅ |
| Exercise library | ✅ | ✅ | ✅ | ✅ |
| Cloud sync (7 days) | ✅ | ✅ | ✅ | ✅ |
| Cloud sync (unlimited) | ❌ | ✅ | ✅ | ✅ |
| Remove ads | ❌ | ✅ | ✅ | ✅ |
| Advanced analytics | ❌ | ✅ | ✅ | ✅ |
| AI workout plans | ❌ | ✅ | ✅ | ✅ |
| Data export CSV/JSON | ❌ | ✅ | ✅ | ✅ |
| Exclusive themes | ❌ | ✅ | ✅ | ✅ |

---

## Key Features Implemented

- [x] Offline-first SQLite with drift ORM
- [x] Cloud sync with conflict resolution
- [x] Google + Apple Sign-In
- [x] Workout logger (sets/reps/weight/duration)
- [x] Rest timer with auto-start on set completion
- [x] Personal records detection
- [x] Estimated 1RM calculator (Epley formula)
- [x] Streak tracking
- [x] Volume/frequency charts (fl_chart)
- [x] Muscle group distribution heatmap
- [x] AdMob integration (banner, interstitial, rewarded)
- [x] RevenueCat subscription management
- [x] GDPR consent flow
- [x] Dark mode (default)
- [x] Export to CSV/JSON

---

## API Endpoints Overview

See `docs/api.md` for full Swagger documentation.

```
POST   /auth/register
POST   /auth/login
POST   /auth/google
POST   /auth/apple
GET    /auth/refresh

GET    /users/me
PATCH  /users/me
DELETE /users/me

GET    /workouts
POST   /workouts
GET    /workouts/:id
PATCH  /workouts/:id
DELETE /workouts/:id

GET    /exercises
POST   /exercises
GET    /exercises/:id

GET    /analytics/summary
GET    /analytics/volume
GET    /analytics/progress/:exerciseId
GET    /analytics/muscles

POST   /sync/push
GET    /sync/pull

GET    /subscriptions/status
POST   /subscriptions/verify
```
