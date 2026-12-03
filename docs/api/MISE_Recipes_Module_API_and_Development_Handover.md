# MISE --- Recipes Module API & Development Handover

**Project:** MISE --- Smart Pantry & Cooking  
**Module:** Recipes, Pantry matching, recommendations, Quick Preview, Cooking Mode and Recipe-to-Shopping integration  
**Deliverable:** D3 · Backend / Flutter integration  
**Document version:** 1.0  
**Date:** 3 December 2026  
**Status:** All 55 planned Recipes Postman requests completed successfully, as reported by the backend developer. Flutter implementation and device testing remain separate tasks.

---

## 0. Purpose --- read this before implementing the Flutter module

This standalone handover follows the organization of the Pantry API & Development Handover. It is intended to be supplied to a teammate's ChatGPT conversation as the agreed Recipes product behaviour, decision log and backend integration contract.

The Recipes module connects:

1. Recipe discovery, search and the three agreed filters.
2. TheMealDB recipe information and images.
3. Estimated or verified duration and difficulty.
4. Current workspace Pantry inventory, canonical ingredients and aliases.
5. Expiry-aware quantity comparisons, shared stock and shopping shortages.
6. Recipe Details and Why This Recipe?
7. Long-press Quick Preview.
8. Dynamic Cooking Mode instructions, Manual/Voice navigation and Finish Cooking.
9. Confirmed missing ingredients added to the Quick Shopping List.

### Instructions to the teammate and their ChatGPT

- Read this entire document before proposing Flutter code.
- Preserve the original Figma flow and the decisions in Section 3. Do not redesign the app, add dietary filters, reintroduce timers or add automatic Pantry deductions.
- Reuse the existing Authentication, Household/Workspace and Pantry contracts. Do not invent endpoints or change existing backend routes.
- Resolve the active workspace through `GET /api/workspaces/context`. Send `workspace.id`, not a household ID, in `X-Workspace-Id`.
- Keep database IDs and provider recipe IDs as strings. Treat normalized quantities as decimal strings; the backend owns quantity arithmetic.
- Use the backend's recipe ranking, ingredient status, expiry handling and shopping shortage calculation. Flutter must not persist a second source of truth.
- Do not expose Groq, TheMealDB, Redis or MySQL credentials in Flutter.
- Work incrementally, one concrete and testable flow at a time. Give exact file paths and complete code directly in chat; avoid explanatory code comments unless requested. Wait for the developer to confirm completion before proceeding.

### Scope boundary

This document covers Recipes and its direct integrations. It does not redefine Authentication, Household, Pantry, Home or full Shopping management APIs. The implemented Recipe-to-Shopping endpoint creates or updates eligible Quick Shopping items; the full Shopping retrieval, claiming, purchasing and restocking workflows belong to Step 50. Cooking Mode is a local Flutter interaction using backend-provided steps, not an inventory-consumption workflow.

---

## 1. Application context and navigation

MISE is a shared pantry and cooking helper. Its core loop is:

**What we have at home → what we can cook → what we need to buy → who buys it.**

It is not a nutrition or calorie-tracking application.

The bottom navigation contains exactly four tabs: **Pantry**, **Recipes**, **List**, **Home**. Recipe Details, Cooking Mode and Quick Preview are secondary screens or overlays, not additional tabs.

### Onboarding and workspace gate

After authentication call `GET /api/workspaces/context`. If `nextScreen` is `ONBOARDING`, the main tabs remain inaccessible. Use the existing Personal Use or Household onboarding path. After onboarding, take the active `workspace.id` from the response.

All Recipes routes apply authentication, onboarding and workspace middleware. A supplied workspace header is a context check, not authorization proof. Personal users see recommendations based on their personal workspace; household users see recommendations based on the active shared household Pantry. The app must clear or invalidate Pantry-dependent recipe state when switching workspaces. Never replay an old Shopping write against a different workspace.

---

## 2. Recipes user flow

### 2.1 Recipes tab (UI-03)

Display recipe cards with the photograph, name, duration, difficulty, ingredient availability and Why Suggested text where appropriate. Use the agreed Figma controls and design system.

- Filters: **All**, **In my pantry**, **Quick meals** only.
- Use the discovery endpoint for both searching and filtering.
- Retain the selected filter during a search. Debounce input (approximately 400 ms is a suggested client default, not a backend rule).
- Use returned ordering; do not independently rank recipes in Flutter.
- Normal tap opens Recipe Details. Long-press opens Quick Preview; releasing closes it.
- An empty Pantry does not prevent general browsing. Empty filter results are valid responses, not failures.

### 2.2 Recipe Details (UI-04)

Display recipe photograph, name, duration and difficulty if available, Why This Recipe?, ingredient requirements with availability indicators, **Add Missing Ingredients to List** and **Start Cooking**.

Use the original recipe `measure` for its displayed requirement; use `pantry.required`, `pantry.available`, `pantry.missing` and `pantry.status` for quantity comparisons. Distinguish sufficient stock, partial stock, absence and uncertainty. Do not treat unresolved measurements as confirmed availability.

There is no separate Preparation section in the agreed final design. Start Cooking does not require every ingredient to be present in MISE, because the user may have obtained food elsewhere. If no usable cooking steps are returned, disable Start Cooking and show a recoverable unavailable state.

### 2.3 Quick Preview

On long-press, request `/api/recipes/:recipeId/preview` (unless already loaded). Display the recipe name, ingredients and concise cooking process. Close on release. No extra buttons, timers, Pantry controls or recommendation scores.

Use each step's `text` field, which is the semantic title when available and the original instruction otherwise. Do not invent a short instruction if a title is absent. A first uncached preview may take time; show loading if needed and discard a response arriving after release. A tap should not also fire the long-press flow.

### 2.4 Cooking Mode (UI-05)

Use the Recipe Details `steps` array. The prototype's five omelette stages are illustrative only; actual recipes can have a different number of steps. French Omelette returned 17 steps during testing.

- Show the current step title and full written instruction at all times.
- Show step number and dynamic progress.
- Support Manual and Voice mode with a shared current-step index.
- Back moves to the previous step; Next moves to the next step; Repeat repeats the current instruction (speech or clear feedback as applicable).
- Disable Back at the first step; do not advance beyond the last step.
- Finish Cooking completes the flow and exits Cooking Mode. It is enabled at the final step.
- Support voice commands **next step**, **repeat**, **back**. Flutter handles permissions, speech recognition and appropriate repeat feedback; preserve manual controls as fallback.
- Keep the screen awake while cooking where supported; release the wake lock on exit.
- Do not implement timers or timer metadata. Times and temperatures in the original instructions remain visible as text.

No network request is needed for each navigation action once recipe data is loaded. Switching modes does not reset progress. There is no backend cooking-session table or Finish Cooking endpoint.

### 2.5 Add Missing Ingredients to List

Pressing the button calls `POST /api/recipes/:recipeId/shopping-list` without a body. The backend recalculates current shortages and writes confirmed requirements to the Quick Shopping List. Flutter must inspect the result summary, including already-covered and review-required outcomes, instead of treating every HTTP 200 as a new item creation.

Unknown quantities and unresolved ingredients are returned for manual review. Do not fabricate a quantity or submit a second automatic request to the Shopping module. No additional confirmation screen is mandatory for confirmed shortages; use the existing design to communicate review cases. Full Shopping UI is a separate module.

---

## 3. Agreed product and backend decisions

### RECIPE-DD-001 --- Provider and recipe identity

TheMealDB provides public recipes, ingredient names and measures, images and source links. Its recipe ID is an opaque string. Do not substitute local Ingredient IDs for provider recipe IDs. The provider catalogue (`/api/recipes/ingredients`) is distinct from the MISE canonical Ingredient catalogue in MySQL.

### RECIPE-DD-002 --- Semantic cooking instructions with deterministic fallback

The backend normalizes provider instruction text and parses structured instructions deterministically. Eligible unstructured recipes can be segmented by Groq into meaningful cooking stages with short descriptive titles. AI must preserve source wording, quantities, order and content; it is not a recipe author. Validation checks ordered source coverage and title/step structure. Invalid AI output, unavailability or rate limits fall back to deterministic steps. A fallback title can be null. The deterministic parser may remove structural list markers; do not require byte-for-byte reconstruction of raw HTML or numbered provider text in Flutter. Whitespace normalization is expected. Semantic title correctness is not independently guaranteed by structural checks.

The provider cache is public recipe data, not a workspace inventory cache. Baseline defaults: successful TheMealDB payloads 86,400 seconds, not-found payloads 300 seconds, request timeout 8,000 ms. Semantic results use a versioned cache key including model, prompt version and source recipe input; default TTL 2,592,000 seconds (30 days). Redis unavailability should not prevent deterministic fallback. These are configurable backend defaults, not frontend constants.

### RECIPE-DD-003 --- Bounded recipe discovery, no Groq calls

Discovery uses the current Pantry to select up to three recognized provider ingredient searches, prioritizing expiring usable stock. Candidate IDs are deduplicated and up to 12 full lightweight recipe records are evaluated. Provider lookups are batched with concurrency four. When the pool is insufficient, first-letter searches for `a` and `b` fill it; an empty Pantry uses this fallback. A name search uses provider name results, capped at 12 candidates. This is bounded discovery, not exhaustive catalogue search or pagination. Lightweight recipe retrieval bypasses semantic step generation and Groq. Workspace inventory is loaded in an authorized context and reused across candidate matching.

### RECIPE-DD-004 --- Recommendation ranking and filter semantics

Ingredient coverage contributes up to 80 points: AVAILABLE weight 1, PARTIALLY_AVAILABLE weight 0.5, all other statuses weight 0. Expiring-soon comparable stock contributes up to 20 points. The resulting score is internal; the client displays explanations, not an invented ranking badge. Ties use available duration (shorter first), then name.

- `ALL`: all discovered candidates in ranked order.
- `IN_MY_PANTRY`: every ingredient requirement must be confirmed AVAILABLE, with at least one ingredient.
- `QUICK_MEALS`: duration no greater than 30 minutes and eligible metadata. The 30-minute threshold is a backend implementation default.

The explanation is generated from stock presence, shortages, unresolved requirements, expiring ingredients and available time metadata. `whySuggested` contains the first two reasons. Do not assume it always includes the expiring-stock or duration reason. With no matching usable stock, it begins with `No matching ingredients are currently available in your Pantry.`

### RECIPE-DD-005 --- Duration and difficulty are not invented facts

The existing `RecipeMetadata` table stores recipe ID, durationMinutes, difficulty, metadataSource and verifiedAt. TheMealDB normalization does not supply these values. Groq estimates total elapsed time including required waiting, and difficulty (`EASY`, `MEDIUM`, `HARD`). Store estimates with source `GROQ_ESTIMATE_LOW`, `GROQ_ESTIMATE_MEDIUM` or `GROQ_ESTIMATE_HIGH` and null `verifiedAt`. Confidence is model-reported, not independently verified accuracy.

Metadata is populated with a backend CLI, not a public endpoint or a Groq call on discovery. Existing verified or manually curated metadata is protected by the implemented normal save logic. Verified metadata and medium/high-confidence estimates are eligible for Quick Meals when the duration is 30 minutes or less. Low-confidence estimates can display as approximate but do not qualify. Unavailable metadata must remain nullable. Show estimates with an approximation marker, e.g. `~10 min`.

### RECIPE-DD-006 --- Ingredient identity

Resolve identity using canonical names, registered aliases, controlled equivalence groups, then exact/controlled uncatalogued Pantry-name fallback. No unrestricted fuzzy matching or AI substitutions. If a synonym group maps to conflicting catalogue IDs, do not merge those identities automatically. Garlic powder is not fresh garlic; chicken thighs are not chicken breast; coconut milk is not cow's milk.

The initial database contains 20 canonical ingredients and 14 aliases after the seed data was restored during testing. The controlled synonym list supplements, but does not replace, these records. Unknown ingredients can remain unresolved; the app must not automatically insert provider names into the canonical catalogue.

### RECIPE-DD-007 --- Measurement normalization

Use the backend's exact scaled BigInt arithmetic at three decimal places. Supported Pantry units are `PIECES`, `KG`, `LITERS`, `PACKS`. Metric measures are converted to these units where reliable. Whole counts can be inferred for explicitly recognized countable ingredient names (e.g. eggs, onions, lemons). Preserve size descriptors but do not claim a specific vegetable size can be verified from Pantry counts.

Do not convert cups, spoons, handfuls, knobs, cloves or ambiguous measures into kilograms/litres/pieces without an established reliable conversion. Fractional pieces or packs are not comparable. Package content conversion is allowed when a PACKS item declares an explicit `packageQuantity` and matching `packageUnit`. For example, two 0.500 KG packs of rice contain 1.000 KG. Do not independently convert weight to volume or pieces to weight in Flutter.

### RECIPE-DD-008 --- Expiry-aware stock, shared allocation

Recipe availability counts non-expired positive batches only, using the active workspace timezone. Today and the next three days count as expiring soon. Undated stock remains usable. Expired stock may still be visible in Pantry but is excluded from recipe availability. This is a conservative inventory rule, not a guarantee of food safety.

Aggregate compatible stock across batches and matching Pantry items. Simulate repeated ingredient requirements in recipe order, using a shared pool and prioritizing expiring-soon quantities. Example: 200 g + 150 g butter required, 300 g usable → 50 g shortage. Incompatible shared units or overlapping non-identical pools remain unverified. Simulation never consumes real stock. A shared line's available amount can be the allocated amount rather than the entire original Pantry total.

### RECIPE-DD-009 --- Presence, availability and Shopping candidates

Availability is distinct from presence. `PRESENT` can coexist with `QUANTITY_UNVERIFIED`. An unmatched identity is not proof of a known exact shortage. The five availability statuses and three presence values are defined in Section 5.

Consolidate confirmed shortages by canonical or controlled identity where compatible. If any repeated requirement in a group is uncertain, route the group for review rather than presenting an incomplete shortage as a complete purchasing quantity. `shoppingCandidates` contains confirmed quantities; `shoppingReviewCandidates` contains unresolved or unsupported requirements. The summary's `needsShoppingCount` counts missing/partial ingredient lines; it is not necessarily the number of actionable Shopping rows.

### RECIPE-DD-010 --- Quick Preview and Cooking navigation

Preview and Details use the same underlying recipe processing. Preview avoids Pantry matching and metadata reads. The dedicated endpoint is an implementation decision to supply the original long-press overlay. Fallback text can be longer than a title. Flutter owns the gesture, local progress, speech and screen-awake behaviour. Do not create endpoints for Back, Repeat, Next or mode changes.

### RECIPE-DD-011 --- No automatic Pantry consumption

**Explicitly agreed with the backend developer:** browsing, previewing, starting cooking, navigating, and pressing Finish Cooking never deduct or modify Pantry quantities. The user manually consumes or updates stock through the existing Pantry APIs. Do not add a recipe consumption endpoint, a cooking session table or a Pantry deduction confirmation screen. The recipe stock allocator is read-only simulation.

### RECIPE-DD-012 --- Recipe-to-Shopping writes and duplicate prevention

On explicit Add Missing Ingredients action, fetch lightweight recipe information outside the database transaction, then revalidate workspace access and calculate shortages inside the same workspace-locked transaction as the Shopping writes. New items use `activeList=QUICK`, `status=TO_BUY`, `source=RECIPE`, and `sourceRecipeId`.

Duplicate prevention applies to pending items for the same workspace, recipe and ingredient identity. Compatible outstanding quantities in `TO_BUY`, `CLAIMED`, `PURCHASED_AWAITING_PANTRY` can cover a shortage. If insufficient, increase an eligible unassigned QUICK / TO_BUY item; if none can safely be edited, return review. Incompatible units requiring a further addition are sent for review. `RESTOCKED` items do not block later purchases. Do not automatically reduce existing quantities when Pantry stock increases. Do not silently merge manual, LOW_STOCK or other-recipe tasks.

The service uses a workspace lock and transaction, not a new database uniqueness constraint. Future Shopping writes must preserve the same locking convention. A database write failure rolls back the transaction; intentionally deferred review candidates do not block confirmed writes. No Pantry stock changes occur.

### RECIPE-DD-013 --- Workspace and cache boundaries

Reuse `authenticate`, `requireOnboarding`, `requireWorkspace`, validation middleware and `workspaceAccessService.withWorkspaceAccess()`. Private Pantry-dependent responses use `Cache-Control: no-store`; the preview route also sets no-store. Public provider and semantic caches must not contain workspace-specific stock. Clear client workspace-dependent state on switching context. Keep all existing Authentication, Household and Pantry contracts intact.

---

## 4. API integration contract

### 4.1 Base URL

| Environment | Base URL |
|---|---|
| Backend computer / Postman | `http://localhost:5000` |
| Android Studio emulator | `http://10.0.2.2:5000` |
| Physical device on same LAN | `http://<backend-computer-LAN-IP>:5000` |
| Deployed backend | HTTPS URL to be supplied |

Backend, MySQL and Redis should be running. Use HTTPS for deployed builds. Every route below includes `/api` explicitly; avoid double-prefixing if the shared client already has `/api` in its base URL.

### 4.2 Headers

```http
Authorization: Bearer <accessToken>
X-Workspace-Id: <active workspace.id>
Accept: application/json
```

Use the existing JWT refresh flow. No JSON body is needed for the Recipe Shopping endpoint. Do not send provider API keys from Flutter.

### 4.3 Response envelope

```json
{
  "success": true,
  "message": "Operation completed successfully",
  "data": {}
}
```

```json
{
  "success": false,
  "message": "Request failed",
  "error": { "code": "VALIDATION_ERROR", "details": [] }
}
```

`error.details` is optional. Branch on HTTP status and `error.code`, not English message text.

### 4.4 Implemented Recipes routes

| Method | Path | Purpose | Success |
|---|---|---|---:|
| GET | `/api/recipes/discover` | Personalized search, filters and ranking | 200 |
| GET | `/api/recipes/search` | Basic name search | 200 |
| GET | `/api/recipes/categories` | Provider categories | 200 |
| GET | `/api/recipes/areas` | Provider areas | 200 |
| GET | `/api/recipes/ingredients` | Provider ingredient names | 200 |
| GET | `/api/recipes/by-ingredient/:ingredientName` | Single-ingredient provider search | 200 |
| GET | `/api/recipes/:recipeId` | Full recipe and Pantry comparisons | 200 |
| GET | `/api/recipes/:recipeId/preview` | Quick Preview | 200 |
| POST | `/api/recipes/:recipeId/shopping-list` | Add or reconcile confirmed shortages | 200 |

Static routes such as `/discover` must precede the dynamic `/:recipeId` route. There is no public metadata generation or cooking consumption route. UI-03, UI-04 and UI-05 principally use discover, details, preview and shopping-list.

### 4.5 Discover recipes

```http
GET /api/recipes/discover?query=French%20Omelette&filter=QUICK_MEALS
```

| Query | Rules |
|---|---|
| `query` | Optional trimmed string, max 100 characters, default empty |
| `filter` | `ALL`, `IN_MY_PANTRY`, `QUICK_MEALS`; default `ALL` |

Unknown query fields and invalid filters are rejected. URL-encode text. No pagination parameter is implemented. No results returns HTTP 200 with an empty `recipes` array.

Illustrative response using the tested omelette metadata and an empty Pantry after seeding:

```json
{
  "success": true,
  "message": "Recipes discovered successfully",
  "data": {
    "query": "French Omelette",
    "filter": "QUICK_MEALS",
    "candidateCount": 1,
    "returnedCount": 1,
    "recipes": [{
      "id": "52915",
      "name": "French Omelette",
      "imageUrl": "https://www.themealdb.com/images/media/meals/yvpuuy1511797244.jpg",
      "category": "Miscellaneous",
      "area": "France",
      "durationMinutes": 10,
      "difficulty": "EASY",
      "metadata": {
        "status": "ESTIMATED",
        "verified": false,
        "estimated": true,
        "confidence": "HIGH",
        "source": "GROQ_ESTIMATE_HIGH",
        "verifiedAt": null
      },
      "isQuickMeal": true,
      "ingredientAvailability": {
        "total": 7,
        "present": 0,
        "available": 0,
        "partiallyAvailable": 0,
        "missing": 2,
        "quantityUnverified": 0,
        "unmatched": 5,
        "expiringSoon": 0,
        "coveragePercent": 0,
        "needsShoppingCount": 2
      },
      "recommendation": {
        "reasons": [
          "No matching ingredients are currently available in your Pantry.",
          "2 ingredients need to be added or topped up.",
          "5 ingredient requirements need further review.",
          "Estimated total time: about 10 minutes."
        ],
        "whySuggested": "No matching ingredients are currently available in your Pantry. 2 ingredients need to be added or topped up."
      }
    }]
  }
}
```

`candidateCount` is the number evaluated before filtering; `returnedCount` is the returned array length. The query field is null for a default unsearched discovery. Neither count is a provider-wide total. Duration, difficulty, source and verifiedAt can be null. `coveragePercent` is weighted Pantry coverage, not a percentage of calories or ingredient mass.

### 4.6 Basic name search

```http
GET /api/recipes/search?query=pasta
```

`query` is required, trimmed, 1–100 characters. `data.recipes` contains lightweight summaries (`id`, `name`, `imageUrl`), not personalized Recipe Cards. No matches returns an empty list. Use Discover for UI-03 personalized search instead.

### 4.7 Categories, areas and provider ingredients

```http
GET /api/recipes/categories
GET /api/recipes/areas
GET /api/recipes/ingredients
```

- `data.categories`: array of `{id, name, imageUrl, description}`; optional provider fields may be null.
- `data.areas`: array of strings.
- `data.ingredients`: array of provider ingredient-name strings.

These are supporting endpoints, not a requirement to add category/area/dietary filters to the Figma screen. The provider ingredient list does not expose local canonical ingredient IDs or aliases.

### 4.8 Basic ingredient search

```http
GET /api/recipes/by-ingredient/chicken%20breast
```

`ingredientName` is a trimmed string of 1–100 characters. Backend translates provider ingredient names to the required format. `data.recipes` contains lightweight summaries, not verified Pantry matches.

### 4.9 Full Recipe Details

```http
GET /api/recipes/52915
```

`recipeId` is a digit string of length 1–32. `data.recipe` contains:

| Field | Type / meaning |
|---|---|
| `id`, `name` | String |
| `imageUrl`, `category`, `area` | String or null |
| `instructions` | Normalized original text |
| `steps` | Array of cooking steps |
| `totalSteps` | Integer, equals steps length |
| `ingredients` | Array of original ingredient entries enriched with pantry data |
| `tags` | String array |
| `sourceUrl`, `youtubeUrl` | HTTPS URL or null |
| `durationMinutes`, `difficulty` | Nullable integer / enum |
| `metadata` | Metadata object as in discovery |
| `isQuickMeal` | Boolean |
| `ingredientAvailability`, `recommendation` | Same structures as discovery |
| `pantryMatch` | Summary of matching statuses and Shopping candidate counts |
| `shoppingCandidates` | Confirmed shortage groups |
| `shoppingReviewCandidates` | Uncertain requirement groups |

Actual tested ingredient response after restoring the seed catalogue:

```json
{
  "name": "Eggs",
  "measure": "3",
  "pantry": {
    "status": "MISSING",
    "stockPresence": "NO_USABLE_MATCH",
    "matchMethod": "ALIAS",
    "ingredient": { "id": "2", "canonicalName": "egg" },
    "required": {
      "comparable": true,
      "quantity": "3.000",
      "unit": "PIECES",
      "conversion": "INFERRED_COUNT",
      "sizeDescriptor": null,
      "reason": null
    },
    "available": { "quantity": "0.000", "unit": "PIECES" },
    "missing": { "quantity": "3.000", "unit": "PIECES" },
    "expiry": {
      "expiringSoon": false,
      "expiringSoonQuantity": "0.000",
      "expiredStockPresent": false,
      "expiredOnly": false,
      "earliestExpiryDate": null
    },
    "allocation": null
  }
}
```

`ingredient` is nullable; never assume every provider ingredient resolves to a local ID. `available` and `missing` may be null. Shared allocation can add `allocation: {mode, reason, allocatedQuantity}`; `mode` is `SHARED_STOCK` when present. `expiry.expiringSoonQuantity` is in the recipe's comparable unit where available; do not interpret a null quantity as zero. Dates use the backend's expiry classification.

Illustrative `pantryMatch` for the seeded empty-Pantry omelette:

```json
{
  "totalIngredients": 7,
  "availableCount": 0,
  "partiallyAvailableCount": 0,
  "missingCount": 2,
  "quantityUnverifiedCount": 0,
  "unmatchedCount": 5,
  "expiringSoonCount": 0,
  "expiredOnlyCount": 0,
  "allAvailable": false,
  "hasMissingIngredients": true,
  "hasUnverifiedIngredients": true,
  "shoppingCandidateCount": 1,
  "shoppingReviewCount": 6,
  "hasShoppingCandidates": true,
  "hasShoppingReview": true
}
```

Example `shoppingCandidates` entry:

```json
{
  "name": "egg",
  "ingredientId": "2",
  "recipeIngredientIndexes": [0],
  "measures": ["3"],
  "measure": "3",
  "status": "MISSING",
  "missing": { "quantity": "3.000", "unit": "PIECES" }
}
```

Example `shoppingReviewCandidates` entry (butter is identified, but a knob is not a supported quantity conversion):

```json
{
  "name": "butter",
  "ingredientId": "10",
  "recipeIngredientIndexes": [1],
  "measures": ["2 knobs"],
  "status": "REVIEW_REQUIRED",
  "missing": null,
  "reasons": ["MISSING_QUANTITY_UNVERIFIED"],
  "requirements": [{
    "recipeIngredientIndex": 1,
    "name": "Butter",
    "measure": "2 knobs",
    "status": "MISSING",
    "missing": null
  }]
}
```

Ingredient indexes are zero-based. Example IDs other than the verified egg ID are illustrative. Multiple recipe lines can share one consolidated candidate; counts of candidate groups need not equal counts of missing ingredient lines.

### 4.10 Quick Preview

```http
GET /api/recipes/52915/preview
```

Abbreviated contract example (the actual omelette has more ingredients and steps):

```json
{
  "success": true,
  "message": "Recipe preview retrieved successfully",
  "data": {
    "preview": {
      "id": "52915",
      "name": "French Omelette",
      "ingredients": [{ "name": "Eggs", "measure": "3" }],
      "steps": [{
        "stepNumber": 1,
        "title": "Prepare ingredients",
        "text": "Prepare ingredients"
      }],
      "totalSteps": 1
    }
  }
}
```

`title` is nullable. `text` is the title or original instruction; preview does not return the full Pantry match or metadata. A missing recipe returns 404; invalid ID returns 400. Preview and Details use the same step-generation source, though a new provider version or a transient AI fallback can change results across independent fetches.

### 4.11 Cooking Mode data

Read `data.recipe.steps` from the Details endpoint. An actual tested semantic step:

```json
{
  "stepNumber": 3,
  "title": "Beat the eggs",
  "instruction": "Crack the eggs into a bowl and beat them with a fork so they break up and mix, but not as completely as you would for scrambled egg."
}
```

Step numbers are one-based; Flutter list indexes are zero-based. For a null title, use `Step N`. Display the full instruction, including any original times or temperatures. Do not invent timer fields. No extra API call for Finish Cooking.

### 4.12 Add missing ingredients to Quick Shopping List

```http
POST /api/recipes/52915/shopping-list
```

No body. The backend recalculates shortages; do not send client-generated quantities or ingredient IDs as input. HTTP 200 may indicate creation, update, existing coverage, no shortage, or review.

Illustrative response showing one confirmed egg requirement. For readability, this example assumes no other review requirements; live responses can include them.

```json
{
  "success": true,
  "message": "Recipe shopping requirements processed successfully",
  "data": {
    "recipeId": "52915",
    "recipeName": "French Omelette",
    "summary": {
      "candidateCount": 1,
      "createdCount": 1,
      "updatedCount": 0,
      "alreadyCoveredCount": 0,
      "reviewCount": 0
    },
    "createdItems": [{
      "id": "101",
      "workspaceId": "5",
      "ingredientId": "2",
      "name": "egg",
      "quantity": "3.000",
      "unit": "PIECES",
      "activeList": "QUICK",
      "status": "TO_BUY",
      "source": "RECIPE",
      "sourceRecipeId": "52915",
      "addedBy": "7"
    }],
    "updatedItems": [],
    "alreadyCovered": [],
    "reviewCandidates": []
  }
}
```

- `createdItems`: newly created serialized Shopping items.
- `updatedItems`: serialized items with `addedQuantity`, the increment applied.
- `alreadyCovered`: entries containing `candidate` and `shoppingItems` already covering the shortage.
- `reviewCandidates`: original review groups and conflicts generated during reconciliation. Conflict entries may include `remainingQuantity` and `shoppingItems`.
- Summary count fields correspond to their outcome arrays; `candidateCount` is the number of confirmed groups evaluated before reconciliation, not the sum of all review and success outcomes.

Disable repeated taps while the operation is in flight. Report actual results (e.g. added, updated, already covered, or review required), and invalidate the Quick Shopping List when a successful change occurs. A retry in the same workspace checks current pending coverage; never auto-replay a mutation after workspace changes. Do not mark the ingredient as now in Pantry merely because a Shopping item was added.

---

## 5. Data and validation rules

### 5.1 Availability states

| `status` | Meaning | Client presentation |
|---|---|---|
| `AVAILABLE` | Sufficient confirmed usable quantity | In pantry |
| `PARTIALLY_AVAILABLE` | Some comparable stock, confirmed shortage | Missing / shortage |
| `MISSING` | No usable matching stock; quantity may be unknown | Missing |
| `QUANTITY_UNVERIFIED` | Quantity/unit/shared-stock uncertainty | Check quantity |
| `UNMATCHED_INGREDIENT` | Identity not resolved | Needs review |

The original In Pantry/Missing indicators must not misrepresent uncertain cases. Use a neutral indication consistent with the design.

### 5.2 Presence and matching method

| `stockPresence` | Meaning |
|---|---|
| `PRESENT` | Positive matching usable stock exists |
| `NO_USABLE_MATCH` | Identity established, no usable matching stock |
| `UNMATCHED` | Identity unresolved |

`matchMethod` can be `CANONICAL_NAME`, `ALIAS`, `CONTROLLED_SYNONYM`, `EXACT_PANTRY_NAME` or null. Ingredient names and aliases are identity evidence, not proof of sufficient stock.

### 5.3 Units and precision

| Unit | Example normalized quantity | Display |
|---|---|---|
| `PIECES` | `"3.000"` | 3 pieces |
| `KG` | `"0.250"` | 250 g or 0.25 kg |
| `LITERS` | `"0.500"` | 500 ml or 0.5 L |
| `PACKS` | `"2.000"` | 2 packs |

Whole counts for PIECES/PACKS; KG/LITERS support three decimals. The original recipe measure may be nullable or unparseable. Never substitute zero for unknown quantities. Required conversion can be `DIRECT`, `METRIC`, `INFERRED_COUNT` or null. Quantity formatting in Flutter is display-only, not a second calculation engine.

### 5.4 Metadata

`metadata.status`: `VERIFIED`, `ESTIMATED`, `UNAVAILABLE`. Metadata confidence can be `LOW`, `MEDIUM`, `HIGH` or null. Duration is total elapsed minutes, not necessarily active prep. Use the backend `isQuickMeal` rather than implementing a different filter rule. Use a neutral placeholder/omit unavailable values instead of displaying 0 min or inventing difficulty.

### 5.5 Review reasons

Implemented review reasons include `INGREDIENT_NOT_IDENTIFIED`, `STOCK_QUANTITY_UNVERIFIED`, `MISSING_QUANTITY_UNVERIFIED`, `INCOMPATIBLE_SHORTAGE_UNITS`, `SHORTAGE_OUT_OF_RANGE`, `INVALID_SHOPPING_REQUIREMENT`, `EXISTING_UNIT_CONFLICT` and `EXISTING_SHOPPING_ITEM_NOT_EDITABLE`. The list is not a guarantee that future versions cannot add reasons. Show actionable neutral feedback, retain original measures, and defer actual manual Shopping creation to the Shopping module.

---

## 6. Important error handling

| HTTP | Error code | Client behaviour |
|---:|---|---|
| 400 | `VALIDATION_ERROR` | Correct invalid ID, query or filter |
| 400 | `WORKSPACE_ID_REQUIRED` | Resolve active workspace and attach header |
| 400 | `INVALID_WORKSPACE_ID` | Correct workspace context |
| 401 | `AUTHENTICATION_REQUIRED` | Restore session / sign in |
| 401 | `TOKEN_EXPIRED` | Existing refresh flow; retry only in valid context |
| 403 | `EMAIL_NOT_VERIFIED` / `ONBOARDING_REQUIRED` if returned | Follow existing verification/onboarding flow |
| 404 | `RECIPE_NOT_FOUND` | Show unavailable recipe; return to list |
| 409 | `WORKSPACE_CONTEXT_CHANGED` | Refresh context; do not replay old write in new workspace |
| 409 | `SHOPPING_ITEM_CHANGED` | Refresh and retry if user still intends action |
| 502 | `INVALID_RECIPE_PROVIDER_RESPONSE`, `RECIPE_PROVIDER_FAILED` | Provider error; offer retry |
| 503 | `RECIPE_PROVIDER_UNAVAILABLE`, `RECIPE_PROVIDER_RATE_LIMITED` | Temporary service state; respect retry guidance |
| 504 | `RECIPE_PROVIDER_TIMEOUT` | Show timeout and retry option |
| 500 | `RECIPE_PROVIDER_NOT_CONFIGURED` or internal failure | Generic error; never expose keys |

The first workspace/validation/recipe errors above are covered by the Postman collection. Provider errors are based on the baseline service; outages were not independently simulated in the completed E2E run. Other errors may be returned by shared middleware or the global handler. AI segmentation failures are normally handled internally by fallback, not exposed to the cooking user as a Groq error.

---

## 7. Flutter implementation requirements

### 7.1 API client and state management

Reuse the existing API client, token store and refresh lifecycle. Use typed models with nullable fields and tolerant parsing of future fields. IDs are strings. Do not hardcode the six test recipes, workspace IDs, credentials or fixed stock quantities. Keep separate loading states for discovery, details, preview and Shopping action.

Refresh discovery on active-workspace change and after relevant Pantry modifications. On a stale asynchronous response, discard data belonging to an older search or workspace. Public preview data may be temporarily reused in memory, but do not share private matching data across workspaces. Respect no-store response headers.

### 7.2 Field-to-screen mapping

| UI | Backend data |
|---|---|
| UI-03 Recipe Cards | `data.recipes`, name, imageUrl, durationMinutes, difficulty, ingredientAvailability, recommendation.whySuggested |
| UI-04 Details | `data.recipe`, ingredients[].pantry, pantryMatch, recommendation, shopping candidate arrays |
| Quick Preview | `data.preview`, ingredients, steps[].text |
| UI-05 Cooking | Details steps[].title, steps[].instruction, totalSteps |
| Add Missing button | POST shopping-list, outcome arrays and summary |

### 7.3 Cooking state

Illustrative Dart state, adapt to the existing state-management pattern:

```dart
int currentStepIndex = 0;
bool isVoiceMode = false;
bool isFinished = false;

final totalSteps = recipe.steps.length;
final progress = totalSteps == 0
    ? 0.0
    : (currentStepIndex + 1) / totalSteps;
```

Use bounds checks, preserve current step on mode switching, stop speech recognition on exit and avoid stale microphone callbacks. Handle denied permissions by keeping Manual mode usable. Keep the written instruction readable and the screen awake during cooking. No timer or inventory mutation.

### 7.4 Loading, empty, error and accessibility states

Support initial load, search/filter refresh, no results, empty In My Pantry, empty Quick Meals, missing image, unavailable metadata, unknown measurements, preview loading, network/provider failure and Shopping submission feedback. Keep existing typography and gestures; label controls for accessibility and keep written instructions visible in Voice mode. Do not interpret an empty list as a failed HTTP request. Do not expose raw stack traces.

---

## 8. Postman testing and verification status

**Collection:** `MISE_Recipes_E2E_Sequential.postman_collection.json`  
**Environment:** `MISE_Recipes_E2E_Local.postman_environment.json`

The collection has 55 ordered requests: 38 read-only regression requests (including rejection tests) and 17 controlled Pantry/Shopping E2E requests. The developer reported that all completed successfully on 3 December 2026. This is local integration testing, not independent production certification.

### 8.1 Folder 01 --- Read-only Recipes regression (38 requests)

1. Health
2. MySQL and Redis readiness
3. Active workspace context
4. Pantry snapshot before read-only tests
5. Reject missing authentication
6. Reject missing workspace
7. Reject malformed workspace
8. Reject different active workspace
9. Categories
10. Areas
11. Provider ingredients
12. Search by recipe name
13. Search no matches
14. Reject missing search query
15. Filter provider by ingredient
16. Discover default
17. Discover ?filter=ALL
18. Discover ?filter=IN_MY_PANTRY
19. Discover ?filter=QUICK_MEALS
20. Discover ?query=French%20Omelette&filter=ALL
21. Discover ?query=French%20Omelette&filter=QUICK_MEALS
22. Discover ?query=MISEZZZNoRecipe928374
23. Reject invalid discovery filter
24. Reject unknown discovery query field
25. Reject invalid recipe ID
26. Missing recipe returns 404
27. Details — Lasagne
28. Details — Chocolate Gateau
29. Details — Teriyaki Chicken Casserole
30. Details — French Omelette
31. Details — Vegan Chocolate Cake
32. Details — Panang Chicken Curry
33. Quick Preview matches Recipe Details
34. Reject invalid preview ID
35. Reject unauthenticated Shopping action
36. Reject invalid Shopping recipe ID
37. Reject unknown Shopping recipe
38. Pantry unchanged after browsing and preview

### 8.2 Folder 02 --- Controlled Pantry and Shopping E2E (17 requests)

1. Guard: empty disposable Pantry
2. Baseline: egg requirement missing
3. Seed fresh eggs in pack (required minus one)
4. Seed one loose egg using alias
5. Combined pieces and packs: AVAILABLE
6. Mark loose egg batch expired
7. Expired egg excluded: PARTIALLY_AVAILABLE
8. Snapshot before Shopping writes
9. Add missing ingredients — create
10. Repeat add — no duplicates
11. Shopping did not modify Pantry
12. Mark remaining fresh pack expired
13. All egg stock expired: MISSING
14. Snapshot before Shopping top-up
15. Add again — update existing task
16. Repeat after top-up — idempotent
17. Final Pantry invariant

### 8.3 Running and resuming tests

Set `baseUrl`, valid `accessToken`, active `workspaceId`. Use the same collection for dependent requests. Folder 01 Request 30 saves `e2eOmeletteDetail` for Request 33's preview comparison. Preserve collection variables and snapshots.

Folder 02 modifies database records. Use a disposable workspace with empty Pantry and no existing pending recipe-generated Shopping items. Set environment `enableFixtureWrites=true` only for this run, execute in order and set it back to false afterward. The collection guards progression with `e2eStage`; a failed prerequisite can skip the next request before it reaches the server. Do not bypass a failed assertion or manually advance past an unverified mutation. After token expiry, renew the access token and restore only the last verified stage if data and snapshots remain unchanged. The test records intentionally remain for inspection; do not rerun without resetting fixtures.

### 8.4 Issues resolved during testing

| Issue | Resolution |
|---|---|
| Empty Pantry gave an unhelpful unmatched explanation | Improved recommendation wording for no usable matching stock and review requirements |
| Eggs and butter returned unmatched | Canonical Ingredient table was empty; restored 20 reference records |
| Egg alias missing | Restored 14 registered aliases; retest confirmed ALIAS, 3.000 PIECES missing |
| Preview comparison parsed undefined | Reran French Omelette Details to restore saved comparison variable |
| Token expired mid-run | Renewed access token and restored valid sequence prerequisites |
| Requests skipped | Enabled disposable fixture flag and respected stage guard |

The developer also reported successful stock-allocation unit tests and six earlier recipe-quality tests. The final E2E result does not independently establish cross-account isolation under concurrent writes, full provider outage behaviour, device microphone recognition or actual Flutter UX.

### 8.5 Metadata estimates recorded in MySQL

| Recipe ID | Recipe | Minutes | Difficulty | Source |
|---|---|---:|---|---|
| 52844 | Lasagne | 70 | MEDIUM | GROQ_ESTIMATE_HIGH |
| 52776 | Chocolate Gateau | 100 | MEDIUM | GROQ_ESTIMATE_HIGH |
| 52772 | Teriyaki Chicken Casserole | 70 | MEDIUM | GROQ_ESTIMATE_HIGH |
| 52915 | French Omelette | 10 | EASY | GROQ_ESTIMATE_HIGH |
| 52794 | Vegan Chocolate Cake | 60 | EASY | GROQ_ESTIMATE_HIGH |
| 53192 | Panang Chicken Curry | 35 | MEDIUM | GROQ_ESTIMATE_HIGH |

All six had null `verified_at`; they are estimates. French Omelette alone qualifies among these six under the current 30-minute cutoff. Default discovery might not include it because the candidate pool is bounded.

---

## 9. Integration dependencies and boundaries

| Dependency | Responsibility |
|---|---|
| Authentication / Workspace | Existing JWT lifecycle, active context and workspace authorization |
| Pantry | Existing ingredient links, stock batches, package content, expiry and manual updates |
| MySQL / Sequelize | Canonical Ingredient catalogue, aliases, metadata, Pantry and Shopping persistence |
| Redis | Public provider payload cache and validated semantic instruction cache |
| TheMealDB | Public recipe data, lookup, provider search |
| Groq | Semantic instruction segmentation and separately requested metadata estimation |
| Shopping | Persist recipe-generated QUICK tasks; full management belongs to Step 50 |
| Flutter | UI, gestures, local progress, microphone permissions and voice navigation |

### Do not implement in this Recipes task

- A replacement Authentication, Household, Pantry or Shopping management API.
- New bottom tabs, dietary filters, nutrition tracking or a timer workflow.
- Automatic Pantry deductions or a recipe cooking-session database.
- A Groq request from the client or a second local recommendation engine.
- Unsupported unit conversions or automatic creation of unknown canonical ingredients.
- A duplicate Shopping task generator in Flutter.
- A public metadata generation route or automatic enrichment of every recipe discovered.

---

## 10. Repository and implementation architecture

The original backend source archive is the baseline; the following additions and modifications were supplied incrementally in Steps 48–49 and confirmed by the developer. The live implementation is authoritative if a discrepancy is discovered.

### 10.1 Request path

`Authentication → Onboarding → Workspace → Validation → Recipe controller → Services → Repositories/models or external provider`

| File (under `src/`) | Responsibility |
|---|---|
| `routes/recipe.routes.js` | Nine route definitions and shared guards |
| `validators/recipe.validation.js` | Search, discovery, recipe ID and ingredient-name schemas |
| `controllers/recipe.controller.js` | Response envelopes and enriched Details, preview and Shopping actions |
| `services/mealDb.service.js` | Provider requests, cache, normalized full/summary/lightweight recipes |
| `services/groq.service.js` | Structured AI completion adapter |
| `services/recipeInstruction.service.js` | Semantic step generation, validation, caching and fallback |
| `utils/recipeInstructions.utils.js` | Deterministic parsing and normalization |
| `services/recipePantryMatch.service.js` | Authorized Pantry context, expiry and matching |
| `utils/recipeMeasure.utils.js` | Exact metric/fraction measurement conversion |
| `utils/recipeIngredientMeasure.utils.js` | Context-aware count interpretation |
| `utils/recipeIngredientIdentity.utils.js` | Controlled equivalent names and identity keys |
| `utils/recipeStockAllocation.utils.js` | Simulated shared-stock allocation |
| `utils/recipeShoppingPlan.utils.js` | Consolidation of confirmed and review shortages |
| `services/recipeDiscovery.service.js` | Candidate discovery and enrichment |
| `services/recipeRecommendation.service.js` | Ranking, filters and explanations |
| `repositories/recipeMetadata.repository.js` | Metadata reads and estimate persistence |
| `services/recipeMetadata.service.js` | Structured duration/difficulty estimation |
| `scripts/enrichRecipeMetadata.js` | Backend-only metadata population CLI |
| `services/recipePreview.service.js` | Lightweight preview representation |
| `repositories/recipeShopping.repository.js` | Locked pending lookup, creation and eligible quantity update |
| `services/recipeShopping.service.js` | Atomic recipe Shopping reconciliation |
| `repositories/ingredient.repository.js` | Canonical catalogue and alias retrieval |
| `services/workspaceAccess.service.js` | Existing authorization and workspace transaction |

Existing Pantry repositories, quantity utilities, expiry utilities and models are reused. The Recipes work requires no new database migration in the agreed implementation.

### 10.2 Backend configuration

Relevant provider configuration names (never actual secrets):

- `THEMEALDB_API_KEY`, `THEMEALDB_BASE_URL`, `THEMEALDB_CACHE_TTL_SECONDS`, `THEMEALDB_NOT_FOUND_CACHE_TTL_SECONDS`, `THEMEALDB_TIMEOUT_MS`.
- `GROQ_API_KEY`, `GROQ_BASE_URL`, `GROQ_MODEL`, `GROQ_TIMEOUT_MS`, `GROQ_MAX_COMPLETION_TOKENS`, `RECIPE_INSTRUCTION_CACHE_TTL_SECONDS`.

The project selected `openai/gpt-oss-120b` as the Groq model and a default 20,000 ms timeout. Configuration may change in deployment; do not hardcode these values in Flutter. Keep `.env` out of source control.

### 10.3 Metadata population (backend only)

From the backend project directory:

```bash
node src/scripts/enrichRecipeMetadata.js 52844 52776 52772 52915 52794 53192
```

The script skips existing estimates and protects verified/manual metadata under its normal execution path. `--force` requests re-estimation of an existing AI estimate. Do not call the CLI from Flutter. Broader metadata coverage is an outstanding deployment task.

### 10.4 Required Ingredient reference data

The initial seed set consists of: milk, egg, rice, chicken breast, tomato, potato, onion, garlic, olive oil, butter, flour, sugar, salt, black pepper, bell pepper, aubergine, courgette, chickpeas, spring onion and carrot.

| Canonical name | Registered aliases |
|---|---|
| egg | eggs |
| tomato | tomatoes |
| potato | potatoes |
| onion | onions |
| carrot | carrots |
| bell pepper | capsicum, sweet pepper |
| aubergine | eggplant, brinjal |
| courgette | zucchini |
| chickpeas | garbanzo beans |
| spring onion | scallion, green onion |
| chicken breast | chicken breasts |

Verify the correct active database and the reference records before testing:

```sql
SELECT DATABASE();
SELECT COUNT(*) AS ingredient_count FROM ingredients;
SELECT COUNT(*) AS alias_count FROM ingredient_aliases;
SELECT i.id, i.canonical_name, a.alias_name
FROM ingredients i
LEFT JOIN ingredient_aliases a ON a.ingredient_id = i.id
WHERE i.canonical_name IN ('egg', 'butter');
```

An empty database must be seeded before Pantry matching tests. Do not blindly reinsert into an existing populated database. The reusable deployment seed script remains pending; restoring these records manually fixed the observed integration failure.

### 10.5 Known implementation limits

- Discovery examines at most 12 candidates; a filter may return zero despite suitable recipes elsewhere in the provider catalogue.
- Metadata exists for a limited set; estimates are not independently verified timings.
- The small Ingredient catalogue and controlled synonyms cannot identify every provider ingredient.
- Uncertain units or shared stock are deliberately not forced into numeric availability.
- First uncached recipe/preview calls may be slower because of the provider or semantic processing.
- Workspace locking is used for duplicate prevention; independent concurrent-request testing remains outstanding.
- Full Shopping management and frontend/device integration are separate pending work.

---

## 11. Handover checklist for the Flutter teammate

- [ ] Read the complete Recipes handover and existing Authentication, Workspace and Pantry handovers.
- [ ] Confirm onboarding and use active `workspace.id` on all Recipes requests.
- [ ] Implement UI-03 using Discover, search and the three agreed filters.
- [ ] Render backend ranking and explanations without a duplicate ranking engine.
- [ ] Handle nullable/estimated metadata and valid empty results.
- [ ] Implement UI-04 with ingredient availability, quantity uncertainty and original recipe measures.
- [ ] Implement long-press Quick Preview; close on release and discard late responses.
- [ ] Implement dynamic Cooking Mode with Manual/Voice shared progress.
- [ ] Implement Back, Repeat, Next, Finish, microphone permissions, written instructions and wake-lock lifecycle.
- [ ] Do not add timers, dietary filters or automatic Pantry consumption.
- [ ] Implement Add Missing Ingredients through the POST endpoint; inspect outcome counts and review candidates.
- [ ] Refresh Shopping state when the full Shopping API is available; do not mark items as present in Pantry after adding to List.
- [ ] Handle session refresh, workspace changes, validation, network failures and stale requests.
- [ ] Test UI with an empty Pantry, matching stock, partial stock, expired stock and uncertain measures.
- [ ] Verify device voice interactions, personal and household workspaces and final integration.
- [ ] Preserve the existing backend API contracts and coordinate any changes with the backend developer.

---

## 12. Copy-paste context for a teammate's ChatGPT

Use the following prompt together with this document:

> We are implementing the Flutter frontend of MISE — Smart Pantry & Cooking. The attached `MISE_Recipes_Module_API_and_Development_Handover.md` is our agreed Recipes module specification, API contract and decision log. Read the full document before proposing code. Follow our existing Figma design and the backend routes exactly; do not redesign completed flows or invent endpoints.
>
> Reuse the existing Authentication, Household/Workspace and Pantry APIs. Complete onboarding before exposing the main tabs, resolve the active workspace using `GET /api/workspaces/context`, and send `workspace.id` in `X-Workspace-Id`. Keep IDs as strings and quantities as decimal strings. The backend is authoritative for recipe matching, expiry, stock allocation, recommendation ranking and Shopping shortages.
>
> Implement the Recipes tab with All, In my pantry and Quick meals only. Use `/api/recipes/discover` for personalized search and filtering. Preserve nullable/estimated metadata and uncertain ingredient statuses. Normal tap opens Recipe Details; long-press opens Quick Preview and release closes it. Use the dynamic steps returned by Recipe Details for Cooking Mode. Manual and Voice modes share the current step. Support next step, repeat and back; keep the written instruction visible and handle microphone permissions. Finish Cooking only completes the local workflow. There are no timers and no automatic Pantry deductions; Pantry updates remain manual.
>
> Add Missing Ingredients to List calls `POST /api/recipes/:recipeId/shopping-list` with no body. Inspect the summary, confirmed and review outcomes; never fabricate shortage quantities or create duplicate tasks locally. Full Shopping management is a separate module. Do not expose Groq or provider credentials to Flutter.
>
> Work incrementally, one concrete testable task at a time. Give exact file paths and complete code directly in chat, without unnecessary explanatory code comments. Wait for the developer to confirm completion and testing before continuing. When a contract is unclear, inspect the current backend response or ask the backend developer rather than inventing fields.

---

## 13. Source and confidence notes

This handover uses the supplied Pantry Markdown handover as the organizational template; the Recipes content is based on the original `src(2).zip` baseline, the confirmed incremental implementation Steps 48–49, the 55-request Recipes E2E Postman collection, the developer's pasted French Omelette response and corrected egg response, reported metadata script output, the agreed Figma/Cooking Mode decisions, and the previous Recipes Flutter integration guide.

The baseline archive predates the subsequent changes; the current local source tree has not been independently re-uploaded and audited as a single snapshot. Completion and successful local testing are recorded as reported by the developer. API fragments labelled illustrative are not raw captures. Where a live serializer or validator differs from an example, inspect the current backend and coordinate the correction. Do not silently change agreed product decisions.

When a contract changes, update the relevant decision, endpoint, example and Postman assertion together and communicate the change to every teammate integrating Recipes.
