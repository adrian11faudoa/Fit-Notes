# FitForge API Documentation

Base URL: `https://api.fitforge.app/v1`  
Auth: Bearer JWT token in `Authorization` header

---

## Authentication

### POST /auth/register
```json
Request:
{
  "email": "user@example.com",
  "password": "SecurePass123!",
  "displayName": "Alex Torres"
}

Response 201:
{
  "user": { "id": "uuid", "email": "...", "displayName": "..." },
  "accessToken": "eyJ...",
  "refreshToken": "eyJ..."
}
```

### POST /auth/login
```json
Request: { "email": "...", "password": "..." }
Response 200: { "user": {...}, "accessToken": "...", "refreshToken": "..." }
```

### POST /auth/google
```json
Request: { "idToken": "google_id_token" }
Response 200: { "user": {...}, "accessToken": "...", "refreshToken": "..." }
```

### POST /auth/apple
```json
Request: { "identityToken": "apple_identity_token", "authorizationCode": "..." }
Response 200: { "user": {...}, "accessToken": "...", "refreshToken": "..." }
```

### POST /auth/refresh
```json
Request: { "refreshToken": "eyJ..." }
Response 200: { "accessToken": "...", "refreshToken": "..." }
```

---

## Users

### GET /users/me
```json
Response 200:
{
  "id": "uuid",
  "email": "user@example.com",
  "displayName": "Alex Torres",
  "avatarUrl": null,
  "isPremium": false,
  "subscriptionTier": "free",
  "subscriptionExpiresAt": null,
  "createdAt": "2024-01-15T10:00:00Z"
}
```

### PATCH /users/me
```json
Request: { "displayName": "Alex T.", "avatarUrl": "https://..." }
Response 200: { ...updated user }
```

### DELETE /users/me
Permanently deletes account and all data (GDPR).
```
Response 204: No Content
```

---

## Workouts

### GET /workouts
Query params: `limit`, `offset`, `from`, `to`, `isCompleted`
```json
Response 200:
{
  "workouts": [
    {
      "id": "uuid",
      "name": "Push Day A",
      "startedAt": "2024-03-01T09:00:00Z",
      "finishedAt": "2024-03-01T09:58:00Z",
      "durationSecs": 3480,
      "totalVolumeKg": 5670.5,
      "isCompleted": true,
      "exerciseCount": 5
    }
  ],
  "total": 187,
  "limit": 20,
  "offset": 0
}
```

### POST /workouts
```json
Request:
{
  "name": "Push Day A",
  "templateId": "uuid-optional",
  "startedAt": "2024-03-01T09:00:00Z"
}
Response 201: { "id": "uuid", "name": "...", ... }
```

### GET /workouts/:id
Full workout with exercises and sets.
```json
Response 200:
{
  "id": "uuid",
  "name": "Push Day A",
  "exercises": [
    {
      "id": "uuid",
      "sortOrder": 0,
      "exercise": {
        "id": "uuid",
        "name": "Bench Press (Barbell)",
        "category": "Chest",
        "primaryMuscle": "Chest"
      },
      "sets": [
        {
          "id": "uuid",
          "setNumber": 1,
          "setType": "warmup",
          "weightKg": 60,
          "reps": 12,
          "isCompleted": true,
          "isPr": false,
          "rpe": null
        }
      ]
    }
  ]
}
```

### POST /workouts/:id/complete
Marks workout complete, calculates volume, detects PRs, updates streak.
```json
Response 200:
{
  "workout": { "id": "uuid", "isCompleted": true, "totalVolumeKg": 5670.5 },
  "newPRs": [
    {
      "exerciseId": "uuid",
      "exerciseName": "Bench Press (Barbell)",
      "recordType": "max_weight",
      "value": 102.5,
      "previousValue": 100
    }
  ]
}
```

---

## Exercises

### GET /exercises
Query: `category`, `muscle`, `equipment`, `search`, `isCustom`
```json
Response 200:
{
  "exercises": [
    {
      "id": "uuid",
      "name": "Bench Press (Barbell)",
      "category": "Chest",
      "primaryMuscle": "Chest",
      "secondaryMuscles": ["Triceps", "Front Deltoids"],
      "equipment": "Barbell",
      "exerciseType": "weight_reps",
      "isCustom": false
    }
  ],
  "total": 850
}
```

### POST /exercises
Create custom exercise.
```json
Request:
{
  "name": "My Custom Exercise",
  "category": "Back",
  "primaryMuscle": "Latissimus Dorsi",
  "equipment": "Cable",
  "exerciseType": "weight_reps"
}
```

---

## Analytics

### GET /analytics/summary
```json
Response 200:
{
  "totalWorkouts": 187,
  "totalVolumeKg": 954210.5,
  "avgSessionDurationMins": 58,
  "currentStreak": 14,
  "longestStreak": 21,
  "mostTrainedMuscle": "Chest",
  "weeklyWorkouts": 4,
  "monthlyVolumeTrend": 12
}
```

### GET /analytics/volume?days=30
```json
Response 200:
{
  "series": [
    { "date": "2024-03-01", "totalVolumeKg": 5670, "workoutCount": 1 },
    { "date": "2024-03-03", "totalVolumeKg": 8230, "workoutCount": 2 }
  ]
}
```

### GET /analytics/progress/:exerciseId?days=90
```json
Response 200:
{
  "exercise": { "id": "uuid", "name": "Bench Press (Barbell)" },
  "progress": [
    { "date": "2024-01-01", "maxWeightKg": 90, "maxReps": 5, "estimated1RM": 105 },
    { "date": "2024-03-01", "maxWeightKg": 102.5, "maxReps": 5, "estimated1RM": 119.4 }
  ]
}
```

### GET /analytics/muscles?days=30
```json
Response 200:
{
  "distribution": [
    { "muscle": "Quadriceps", "volumeKg": 12400, "percentage": 28, "workoutCount": 8 },
    { "muscle": "Chest", "volumeKg": 9800, "percentage": 22, "workoutCount": 10 }
  ]
}
```

### GET /analytics/insights (Premium only)
```json
Response 200:
{
  "insights": [
    "Volume up 12% vs last month — excellent progressive overload!",
    "14-day streak! Consistency is the #1 driver of results."
  ]
}
```

---

## Cloud Sync

### POST /sync/push
Push local changes to cloud (offline-first reconciliation).
```json
Request:
{
  "deviceId": "device-uuid",
  "lastSyncAt": "2024-03-01T08:00:00Z",
  "changes": [
    {
      "entityType": "workout",
      "entityId": "uuid",
      "operation": "create",
      "payload": { ...workout data },
      "changedAt": "2024-03-01T09:58:00Z"
    }
  ]
}
Response 200:
{
  "accepted": 5,
  "rejected": 0,
  "conflicts": []
}
```

### GET /sync/pull?since=2024-03-01T08:00:00Z
Pull server changes since last sync.
```json
Response 200:
{
  "changes": [...],
  "serverTime": "2024-03-01T10:30:00Z"
}
```

---

## Subscriptions

### GET /subscriptions/status
```json
Response 200:
{
  "tier": "free",
  "isPremium": false,
  "expiresAt": null
}
```

### POST /subscriptions/verify
Verify RevenueCat receipt after purchase.
```json
Request: { "receiptData": "...", "productId": "fitforge_pro_monthly" }
Response 200: { "tier": "pro_monthly", "isPremium": true, "expiresAt": "2024-04-01T..." }
```

---

## Error Responses

All errors follow this format:
```json
{
  "statusCode": 400,
  "message": "Validation failed",
  "errors": ["name must be a string"],
  "timestamp": "2024-03-01T10:00:00Z",
  "path": "/workouts"
}
```

| Code | Meaning |
|---|---|
| 400 | Bad Request — validation error |
| 401 | Unauthorized — missing/invalid token |
| 403 | Forbidden — premium feature, resource ownership |
| 404 | Not Found |
| 409 | Conflict — duplicate entry |
| 422 | Unprocessable Entity |
| 429 | Too Many Requests — rate limited |
| 500 | Internal Server Error |
