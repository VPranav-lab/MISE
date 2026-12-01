# MISE – Flutter app

Smart Pantry & Cooking — HCI 2026–2027, Deliverable 3.
Android app built with Flutter. This document covers **Frontend A**
(theme and shared widgets, authentication, Pantry, Add Food with barcode
scanning, Recipes, Cooking). Frontend B sections will be added by its owner.

## Run it

Requirements: Flutter 3.50+ (stable), Android SDK with API 37 installed
(`compileSdk = 37`, required by `permission_handler`), an emulator or an
Android device running **Android 7.0 (API 24) or newer**.

```bash
cd frontend
flutter pub get
flutter run                                   # emulator, backend on the host
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:5050   # other URL
```

The backend URL is chosen at build time with `API_BASE_URL`
(default `http://10.0.2.2:5000`, the emulator's alias for the host).
Plain HTTP is allowed **in debug builds only**; release builds require HTTPS.

> macOS: port 5000 is used by the AirPlay Receiver. Either turn it off
> (System Settings → General → AirDrop & Handoff) or run the backend on
> another port and pass that port in `API_BASE_URL`.

Checks:

```bash
flutter analyze   # no issues expected
flutter test      # widget and unit tests, no device needed
```

## What Frontend A delivers

| Area | Screens | Notes |
|---|---|---|
| Design system | — | Tokens from the handover (colours, spacing, radii, Inter type scale), atoms and molecules in `lib/widgets/`, debug gallery in `lib/dev/` |
| Authentication | AUTH-01 Welcome → 07 New password, Splash, "Can't reach MISE" | Real backend API (`docs/api/MISE_Authentication_API.md`): secure token storage, single-flight refresh, session restore at launch, generic messages that never reveal whether an account exists |
| Pantry | UI-01 | Search, All / Expiring soon / Low stock filter, −/+ (fractions kept, never negative), swipe-right delete with confirmation **and** a tap menu as visible alternative |
| Add Food | UI-02, Barcode result overlay | Validated form, date picker, camera scanner (EAN/UPC) with vibration, "Product found!" prefills name/unit/storage — **never the expiry date** |
| Recipes | UI-03, UI-04, Quick preview | Ranked from the real pantry (expiring food first), "Why suggested" explanation, In pantry / Missing with missing amount, long-press preview closing on release, missing items sent once to the shopping list |
| Cooking | UI-05 | Steps 1–5 with progress, Manual / Voice (keeps the step), spoken "next step" / "repeat" / "back", steps read aloud, Finish only on the last step, screen kept on |

## Code map

```
lib/
  core/        api/ (ApiClient, ApiException) · session/ · router/ · theme/ · workspace/
  features/    auth/ · pantry/ · recipes/ · cooking/   (models, data, controller, screens)
  widgets/     atoms/ · molecules/   (shared with Frontend B)
  dev/         debug-only pages (design gallery, temporary onboarding, dev menu)
test/          one test file per widget, controller and flow; helpers/ has a fake backend
```

State management: `provider` + `ChangeNotifier`. Navigation: `go_router`
with redirects driven by `SessionController`.

## Contracts with the rest of the team

**Frontend B**
- Use `context.read<ApiClient>()` for every request: tokens, refresh and
  error envelopes are handled there; failures arrive as `ApiException.code`.
- Session and mode: `context.watch<SessionController>()` (`account.user`,
  `account.workspace`, `needsOnboarding`, `logout()`).
- Replace `OnboardingPlaceholder` (`/onboarding`) and call
  `session.onboardingCompleted(account)` once the user has chosen a mode.
- Wrap the tab shell (Pantry, Recipes, List, Home) with `WorkspaceScope`;
  the Pantry and Recipes controllers then live per workspace.
- Implement `ShoppingHandoff.addMissing()` (recipe → Quick Shopping); the
  current local version only avoids duplicates.
- Restock: add to the pantry through `PantryController.add()` — identical
  product + expiry merges into the existing line.
- The debug-only dev menu (`/dev`, log out + gallery) disappears once
  Account Settings exist.

**Backend (pending endpoints)**
- Pantry CRUD, recipe list, barcode lookup: screens already depend only on
  `PantryRepository`, `RecipeRepository` and `ProductLookup`; API
  implementations will replace the local ones without UI changes.
- Persisted onboarding completion (today kept in memory after verification).

## Differences from D2

- Added **Minimum stock (optional)** in Add Food, so new items can become
  "Low stock" (FR2).
- Added **"Type the code instead"** in the scanner (refused camera,
  damaged code, emulator demos) and a **Product not found** dialog.
- Fixed D2 data inconsistencies: Spinach is in the demo pantry, so recipe
  availability and alerts match it; salt is "a pinch", not 1 tablespoon.
- Fixed typos: "Recipes", "View recipe", "tablespoons".
- Statuses are computed from data: expiring soon = within 3 days; passed
  dates show "Expired · please check".

## Not yet done

- End-to-end test against the deployed backend (needs its `.env`).
- Pantry, Recipes and barcode lookup use on-device data until the backend
  exposes them.
- Test on a physical device: real voice commands, vibration, camera.
