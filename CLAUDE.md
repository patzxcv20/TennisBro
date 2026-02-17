# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

This is a pure Xcode project (no SPM dependencies, no CocoaPods). Build via Xcode or CLI:

```bash
# Build iOS app
xcodebuild -project TennisBro.xcodeproj -scheme TennisBro -sdk iphonesimulator -configuration Debug build

# Build watchOS app
xcodebuild -project TennisBro.xcodeproj -scheme TennisBroWatch -sdk watchsimulator -configuration Debug build
```

There are no tests, linters, or CI/CD configured.

## Architecture

**MVVM with shared scoring engine across iOS and watchOS.**

### Shared (`Shared/`)
Code compiled into both targets:
- **ScoreEngine** — Pure functional, stateless tennis scoring logic (regular games, tiebreaks, sets, match completion). This is the source of truth for scoring rules.
- **MatchState** — Codable struct representing the full match state, synced between devices.
- **Constants** — Message keys and command strings for WatchConnectivity and MultipeerConnectivity.
- **StateMergeResolver** — Latest-wins conflict resolution for incoming `MatchState`. Accepts incoming state if it has a different `matchId`, a newer `lastUpdatedAt`, or a higher `stateVersion`. Used by both iOS and watchOS connectors to avoid applying stale state.

### iOS App (`TennisBro/`)
- **Models**: `Match` and `Player` are SwiftData `@Model` entities for persistence. `Match` converts from `MatchState` when saving history. `TennisScoring` is a convenience wrapper around `ScoreEngine` for creating new matches.
- **ViewModels**:
  - **MatchViewModel** — Central match coordinator. Manages state, undo history, and syncs to both MultipeerService (opponent iPhone) and WatchConnector (paired Watch).
  - **NearbyViewModel** — Manages peer discovery state (searching, selected peer) via MultipeerService.
- **Services**:
  - **MultipeerService** — MCNearbyServiceAdvertiser/Browser for peer-to-peer iPhone discovery (service type: `tennisbro-match`).
  - **WatchConnector (iOS)** — Sends match state to Watch; receives score commands and fitness data back.
  - **HealthService** — HealthKit queries (less used; Watch provides fitness data directly).
- **Views**: `NameSetupView` (first-launch player name entry), `HomeView`, `MatchSetupView`, `NearbyPlayersView` (peer discovery), `MatchConfirmView` (pre-match settings like serve), `ScoreboardView` (live scoring), `MatchHistoryView`, `MatchDetailView` (past match details + watermark photo save), `MatchStatsStickerView` (semi-transparent sticker overlay rendered via `ImageRenderer` for watermark compositing).

### watchOS App (`TennisBroWatch/`)
- **WatchMatchViewModel** — Receives match state from iPhone, can score points locally (sends commands back to iPhone), integrates with WorkoutService and MotionService.
- **WatchConnector (watchOS)** — Mirror of the iOS connector; sends score/undo commands and fitness data to iPhone.
- **WorkoutService** — HKWorkoutSession for heart rate, calories, elapsed time during matches.
- **MotionService** — CMMotionManager-based arm pump gesture detection. Uses dot product of `userAcceleration` with `gravity` for orientation-independent vertical acceleration. Detects 2 consecutive up-down pump motions (state machine: idle → upDetected → downDetected → secondUp → trigger). Triggers `scorePoint(for: 1)` with haptic feedback. 3s cooldown between triggers, 1.5s cycle timeout.
- **Views**: `WatchScoreView` (live scoring on wrist + arm pump gesture toggle), `WatchFitnessView` (heart rate, calories, duration display).

### Communication Flow
1. iPhone starts match → sends `MatchState` to Watch via WatchConnectivity
2. Watch scores point → sends command to iPhone
3. iPhone runs `ScoreEngine`, updates state → sends updated `MatchState` back to Watch
4. Match ends → Watch sends fitness data (calories, HR) → iPhone saves to SwiftData
5. iPhone app killed → Watch detects via `sessionReachabilityDidChange` → cancels match and shows disconnection alert

**iPhone → Watch (match state):** Always calls `updateApplicationContext()` to persist latest state, plus `sendMessage()` for real-time delivery when Watch is reachable. Watch re-checks `receivedApplicationContext` on session activation and on `scenePhase` returning to `.active` to recover state after long idle/suspend.

**Watch → iPhone (commands, fitness):** Uses `sendMessage()` with `transferUserInfo()` fallback.

**State sync strategy:** Both connectors use `StateMergeResolver.shouldAccept(incoming:over:)` before applying received state, implementing latest-wins conflict resolution based on `lastUpdatedAt` and `stateVersion` fields on `MatchState`. Every mutation increments `stateVersion` and updates `lastUpdatedAt`.

## Key Conventions
- Deployment targets: iOS 17.0, watchOS 10.0
- All ViewModels are `@MainActor ObservableObject`
- No external dependencies — only native Apple frameworks (SwiftUI, SwiftData, WatchConnectivity, MultipeerConnectivity, HealthKit, PhotosUI, Combine)
- Scoring logic changes go in `ScoreEngine`; never duplicate scoring rules in ViewModels or Views
- `TennisBro/Info.plist` contains `NSPhotoLibraryAddUsageDescription` for saving watermarked photos; merged with auto-generated plist via `GENERATE_INFOPLIST_FILE = YES`
