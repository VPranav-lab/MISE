ḍ# MISE — Shopping Module
## API and Development Handover

**Version:** 1.0 — implementation handover, live integration verification incomplete  
**Date:** 5 December 2026  
**Development stage:** 50.11  
**Audience:** Flutter developers, backend developers, testers and project teammates  
**Technology:** Node.js, Express, Sequelize, MySQL, Redis, Postman

---

## 1. Executive summary

The Shopping module connects planned purchases, recipe ingredient shortages and automatic Pantry replenishment requirements to a shared purchasing and restocking lifecycle. Quick Shopping and Monthly Shopping use the same Shopping task records and lifecycle endpoints. Personal mode supports direct purchase, while Household mode supports shared buyer coordination. Monthly planning supports advance planning, a purchasing window that runs from the 16th of the previous month to the end of the 15th of the designated month, read-only historical snapshots, and automatic rollover of unfinished requirements.

The implementation through Step 50.9C was reported complete. The user confirmed that all Personal Shopping tests in Step 50.10A passed. The server startup and graceful shutdown logs also confirmed that MySQL, Redis and the monthly job initialize and shut down successfully. The remaining live integration tests have not been confirmed. This handover is suitable for frontend implementation and review, not a declaration that all integration tests passed.

**Evidence and scope:** This document is based on the confirmed implementation steps, full service code supplied in the conversation, the user's actual Quick Shopping response, and the available Step 50.10B Postman collection/environment. The earlier complete backend archive and SQL file could not be reopened in the current session because access was denied. The currently available `MISE.zip` contains design assets, not the current backend source. Endpoint details not directly observed are documented as intended contracts and must be checked against the current controllers/validators before release. Earlier decision IDs are retained where recoverable; no missing historical ID-to-rule mapping is invented.

## 2. Scope and development history

| Step | Work | Status |
|---|---|---|
| 50.1–50.2 | Architecture, business rules, configuration, repositories, validators | Implementation reported complete |
| 50.3–50.5 | Quick Shopping retrieval, creation, Personal-mode refinement, item management | Implementation reported complete |
| 50.6 | Household buyer coordination | Implementation reported complete |
| 50.7A–B | Purchase and transactional Pantry restocking | Implementation reported complete |
| 50.8A–C | Monthly foundation, item management and shared lifecycle | Implementation reported complete |
| 50.8C.1 | Revised activation and deadline rule | Implementation reported complete |
| 50.8D–E | Closure, rollover, job scheduling and request-time catch-up | Implementation reported complete |
| 50.9A–C | LOW_STOCK release reconciliation, Recipe review and purchased summary | Implementation reported complete |
| 50.10A | Personal Quick Shopping E2E | All tests passed, user confirmed |
| 50.10B–G | Household, LOW_STOCK, Recipe, Monthly, rollover and regression | Live execution outstanding |
| 50.11 | API and development handover | This document |
| 50.12 | GitHub commit, push and PR | Pending |

## 3. Shared API conventions

Local base URL: `http://localhost:5000`.

Every Shopping request requires an authenticated user and the currently accessible workspace:

```http
Authorization: Bearer <accessToken>
X-Workspace-Id: <workspaceId>
Accept: application/json
Content-Type: application/json
```

Content-Type is needed when sending JSON. Do not send the user ID, source, status, assigned buyer state, or workspace mode as arbitrary mutable fields; the server derives them from authentication and business operations. Only the assignment endpoint accepts the target buyer ID as part of its request.

IDs should be handled as strings in Flutter (database IDs may exceed safe JavaScript integer ranges). Quantities are decimal strings, e.g. `"2.600"`. Do not convert identifiers to floating point. Use unit-aware quantity controls and preserve server precision. Dates such as expiry dates are local calendar dates (`YYYY-MM-DD`); lifecycle timestamps are ISO 8601 instants. Use the plan's stored timezone for its deadline display.

Success envelope:

```json
{
  "success": true,
  "message": "Quick shopping list retrieved successfully",
  "data": {}
}
```

Error envelope (representative; exact message/details depend on middleware):

```json
{
  "success": false,
  "error": {
    "code": "SHOPPING_ITEM_NOT_FOUND"
  }
}
```

Use HTTP status and `error.code` to drive handling, not the English message. Expected status codes: 200 success, 201 creation, 400 invalid input, 401 authentication required, 403 forbidden, 404 not found, 409 state/context conflict, 500 unexpected server error. Authentication and workspace access may reject a request before the Shopping validator or service. A GET request can process overdue monthly transitions; it is not guaranteed to be free of database writes.

### 3.1 Endpoint inventory (14 Shopping endpoints)

| Method | Path | Expected success | Purpose |
|---|---|---:|---|
| GET | `/api/shopping/items` | 200 | Pending Quick list |
| POST | `/api/shopping/items` | 201 | Create manual Quick requirement |
| GET | `/api/shopping/items/:itemId` | 200 | Shopping task details |
| PATCH | `/api/shopping/items/:itemId` | 200 | Edit eligible Quick manual item |
| DELETE | `/api/shopping/items/:itemId` | 200 | Delete eligible Quick manual item |
| POST | `/api/shopping/items/:itemId/claim` | 200 | Self-claim in Household |
| POST | `/api/shopping/items/:itemId/assign` | 200 | Administrator assigns buyer |
| POST | `/api/shopping/items/:itemId/release` | 200 | Release claim |
| POST | `/api/shopping/items/:itemId/purchase` | 200 | Mark bought |
| POST | `/api/shopping/items/:itemId/restock` | 200 | Save actual purchased stock to Pantry |
| GET | `/api/shopping/monthly` | 200 | Monthly Plan, navigation and summary |
| POST | `/api/shopping/monthly/items` | 201 | Create monthly requirement |
| PATCH | `/api/shopping/monthly/items/:itemId` | 200 | Edit eligible monthly requirement |
| DELETE | `/api/shopping/monthly/items/:itemId` | 200 | Delete eligible monthly requirement |

**ID distinction:** Quick item detail/CRUD and the five lifecycle actions use `shopping_items.id`. Monthly requirement PATCH/DELETE use `monthly_plan_items.id`. The lifecycle actions for monthly requirements still use the linked **Shopping task ID**, never the monthly requirement ID or the parent plan ID. Confirm the exact linked ID field in the current monthly serializer when binding the Flutter model.

## 4. Data model and state machine

| Dimension | Values |
|---|---|
| Workspace mode | `PERSONAL`, `HOUSEHOLD` |
| Household role | `ADMIN`, `MEMBER`; null in Personal |
| Shopping list | `QUICK`, `MONTHLY` |
| Shopping status | `TO_BUY`, `CLAIMED`, `PURCHASED_AWAITING_PANTRY`, `RESTOCKED` |
| Shopping source | `MANUAL`, `LOW_STOCK`, `RECIPE`, `MONTHLY_ROLLOVER` |
| Monthly plan status | `PLANNING`, `ACTIVE`, `CLOSED` |
| Monthly priority | `ESSENTIAL`, `OPTIONAL` |

```mermaid
stateDiagram-v2
    [*] --> TO_BUY
    TO_BUY --> CLAIMED: Household claim / assign
    CLAIMED --> TO_BUY: Release
    CLAIMED --> PURCHASED_AWAITING_PANTRY: Assigned buyer purchases
    TO_BUY --> PURCHASED_AWAITING_PANTRY: Personal direct purchase
    PURCHASED_AWAITING_PANTRY --> RESTOCKED: Buyer restocks
    RESTOCKED --> [*]
```

- Personal users do not claim, assign or release. The primary action after creation is Mark bought; eligible manual requirements can be edited/deleted before that.
- Household users must claim or be assigned before buying. Administrators may assign any current household member (including themselves). To change an assignment, release then assign again; do not overwrite a claim.
- Mark bought changes Shopping state only. It sets the recorded buyer and purchase timestamp; it does not add stock. Personal purchases set the buyer to the current user without a claim timestamp.
- Restock adds actual inventory and completes the Shopping task in one transaction. Duplicate purchase/restock attempts are rejected. There is no general undo-purchase or undo-restock endpoint in this scope.
- Completed tasks disappear from pending Quick Shopping but remain accessible as completed records. Closed monthly history is retained independently of subsequent Quick task progress.

### 4.1 Source-specific rules

| Source | Origin | Direct manual edit/delete | Duplicate policy |
|---|---|---|---|
| `MANUAL` | Explicit user entry | Eligible unclaimed task only, subject to ownership/role | Separate entries, even identical names |
| `LOW_STOCK` | Pantry threshold reconciliation | No | Existing automatic product identity uniqueness |
| `RECIPE` | Explicit recipe shortage action | No | Existing recipe shortage deduplication |
| `MONTHLY_ROLLOVER` | Unfinished closed monthly requirement | No under the existing manual-only management rule | Original task retained, not cloned |

Sources remain separate. A manual Milk task may coexist with a Recipe Milk task and a LOW_STOCK Milk task; no cross-source automatic merge is implemented. This may lead to overlapping quantities, which should be visible to users rather than silently merged.

### 4.2 Permission matrix

All rows assume a valid workspace, eligible current lifecycle state and (for monthly items) a plan that permits the operation. Use backend permission flags instead of recomputing permissions from this table.

| Action | Personal | Household admin | Household member |
|---|---|---|---|
| View / create | Yes | Yes | Yes |
| Edit/delete own unclaimed manual item | Yes | Yes | Yes |
| Edit/delete another user's unclaimed manual item | N/A | Yes | No |
| Self-claim | No | Yes | Yes |
| Assign buyer | No | Yes | No |
| Release own claim | No | Yes | Yes |
| Release another buyer's claim | No | Yes | No |
| Purchase unclaimed item | Yes | No | No |
| Purchase claimed item | N/A | Only assigned buyer | Only assigned buyer |
| Restock purchased item | Recorded buyer | Recorded buyer | Recorded buyer |
| Edit/delete closed monthly requirement | No | No | No |

## 5. Quick Shopping API

### 5.1 GET `/api/shopping/items`

No body. Returns pending tasks from every source for the active workspace. Example below reproduces the observed shape with empty sections:

```json
{
  "success": true,
  "message": "Quick shopping list retrieved successfully",
  "data": {
    "workspaceId": "3",
    "activeList": "QUICK",
    "workspaceMode": "PERSONAL",
    "role": null,
    "currentUserId": "3",
    "summary": {
      "totalPending": 0,
      "toBuyCount": 0,
      "claimedCount": 0,
      "purchasedAwaitingPantryCount": 0,
      "assignedToMeCount": 0
    },
    "sections": {
      "toBuy": [],
      "claimed": [],
      "purchasedAwaitingPantry": []
    }
  }
}
```

Personal UI can omit the empty claimed section. Household UI should display buyer/contributor information where present. Do not count RESTOCKED tasks in pending totals. In Household mode use the current user's permissions to determine the appropriate actions on each row.

### 5.2 Shopping item response model

The following fields were present in the user's observed Quick Shopping response. The illustrative object represents a manual unclaimed Personal task; IDs and timestamps are examples, not real fixtures.

```json
{
  "id": "42",
  "workspaceId": "3",
  "monthlyPlanItemId": null,
  "ingredientId": null,
  "ingredient": null,
  "name": "Rice",
  "quantity": "3.000",
  "unit": "PIECES",
  "notes": null,
  "activeList": "QUICK",
  "status": "TO_BUY",
  "source": "MANUAL",
  "sourceRecipeId": null,
  "sourcePantryItemId": null,
  "restockedPantryItemId": null,
  "addedBy": "3",
  "assignedTo": null,
  "contributor": {
    "id": "3",
    "username": "test_user",
    "firstName": "Test",
    "lastName": "User",
    "displayName": "Test User"
  },
  "buyer": null,
  "isSystemGenerated": false,
  "isAddedByMe": true,
  "isAssignedToMe": false,
  "claimedAt": null,
  "purchasedAt": null,
  "restockedAt": null,
  "rolledOverAt": null,
  "createdAt": "2026-12-05T12:00:00.000Z",
  "updatedAt": "2026-12-05T12:00:00.000Z",
  "permissions": {
    "canEdit": true,
    "canDelete": true,
    "canClaim": false,
    "canAssign": false,
    "canRelease": false,
    "canMarkBought": true,
    "canRestock": false
  }
}
```

`ingredient`, when resolved, includes `id` and `canonicalName`. `sourcePantryItemId` may become null if the original Pantry item is deleted; LOW_STOCK still retains its internal product identity. `monthlyPlanItemId` remains available on rolled-over tasks. `contributor` and `buyer` can be null; do not assume all tasks are user-created. `isSystemGenerated` is not a substitute for source or permissions: the observed RECIPE item had `isSystemGenerated: false` but could not be edited or deleted.

| Flag | UI meaning |
|---|---|
| `canEdit` | Enable edit |
| `canDelete` | Enable delete |
| `canClaim` | Enable self-claim |
| `canAssign` | Enable buyer selector |
| `canRelease` | Enable release |
| `canMarkBought` | Enable Mark bought |
| `canRestock` | Enable Add details & save to Pantry |

### 5.3 POST `/api/shopping/items`

Creates one manual requirement. Example body:

```json
{
  "name": "Eggs",
  "quantity": "3.000",
  "unit": "PIECES",
  "notes": "For breakfast"
}
```

Expected 201 with `data.workspaceId` and `data.item`. Name, positive quantity and supported unit are required; notes may be omitted or null. Use the same unit values supported by the Pantry validator (observed examples: `PIECES`, `PACKS`, `LITERS`). Verify the complete enum, string-length bounds and maximum quantity from current validators rather than hard-coding unverified values. Count units require whole quantities. Source and status are server-controlled; repeated identical manual submissions create separate tasks, so disable the submit button while the request is in flight.

### 5.4 GET `/api/shopping/items/:itemId`

No body. Returns the accessible Shopping task including current permissions, even when completed, as appropriate to the existing detail route. Quick UI should not list restocked tasks as pending. Unknown/deleted IDs return 404. Monthly requirement views should use the Monthly endpoint and linked IDs rather than assuming this detail route is a replacement for monthly history.

### 5.5 PATCH `/api/shopping/items/:itemId`

Partial update for an eligible unclaimed manual Quick requirement. Example:

```json
{
  "quantity": "5.000",
  "notes": null
}
```

Fields: name, quantity, unit, notes. Omitted fields are unchanged; null clears notes. Resulting unit/quantity combination must be valid. Empty update is rejected. No-op updates return `changed: false`; actual changes return `changed: true` with the updated item. Names can resolve to canonical ingredients. Claimed, purchased and restocked tasks are not editable through manual CRUD. Non-manual sources are not editable. Non-owner Household member is forbidden; admin can manage eligible manual tasks.

### 5.6 DELETE `/api/shopping/items/:itemId`

No body. Intended success data includes `workspaceId`, `itemId`, `deleted: true`. Only eligible unclaimed manual requirements can be deleted. Deleting a Shopping task does not reduce Pantry stock. This endpoint is not a test-data cleanup endpoint for LOW_STOCK or RECIPE records.

## 6. Purchasing lifecycle API (Quick and Monthly)

All endpoints below operate on the Shopping task ID. A monthly task must belong to an ACTIVE plan to enter the purchasing lifecycle. For rolled-over tasks, the Quick lifecycle applies, even though the task retains its monthly link. Do not let a stale closed-month screen initiate actions on transferred tasks; refresh and navigate to Quick Shopping.

| Endpoint suffix (POST) | Body | Expected result |
|---|---|---|
| `/claim` | None | `TO_BUY` → `CLAIMED`, current household user assigned |
| `/assign` | `{"userId":"7"}` | `TO_BUY` → `CLAIMED`, target member assigned by admin |
| `/release` | None | `CLAIMED` → `TO_BUY`, buyer/claim time cleared, possible LOW_STOCK removal |
| `/purchase` | None | `PURCHASED_AWAITING_PANTRY`, purchase timestamp recorded |
| `/restock` | Pantry item payload | `RESTOCKED`, actual stock saved |

All use `/api/shopping/items/:itemId` as prefix. The assignment request field `userId` is confirmed by the available Household collection; verify against the deployed validator before binding. Successful normal lifecycle responses have `data.workspaceId` and `data.item`. For monthly actions the supplied service also returns `planStatus` and `monthlyItem` when the task still belongs to MONTHLY. After rollover the response follows the Quick shape.

### 6.1 Release special case

When a LOW_STOCK task is released, it is recalculated from current Pantry inventory in the same transaction. If no replenishment is required, the task may be removed instead of returned:

```json
{
  "success": true,
  "message": "Shopping item released successfully",
  "data": {
    "workspaceId": "2",
    "itemId": "42",
    "removed": true,
    "item": null
  }
}
```

Handle nullable `item` here explicitly. Refresh the pending list; do not deserialize a null item as an error. For other sources release retains the task and returns it to TO_BUY.

### 6.2 Restock request and response

Use Pantry creation details. Example with actual quantity four pieces (planned quantity three):

```json
{
  "name": "Eggs",
  "quantity": "4.000",
  "unit": "PIECES",
  "storageLocation": "FRIDGE",
  "expiryDate": null,
  "minimumStock": "0.000"
}
```

Optional package metadata follows the Pantry validator (`packageQuantity`, `packageUnit` where applicable). Storage, expiry and package compatibility follow the existing Pantry rules. If the task is LOW_STOCK, the original Pantry product identity and unit are enforced; do not let an arbitrary user-entered name/barcode replace them. The service resolves the source Pantry item or stored identity (`B:` barcode, `N:` name). The actual quantity may differ from the planned one.

Abbreviated intended response data (not a complete Pantry serializer):

```json
{
  "workspaceId": "3",
  "item": {
    "id": "42",
    "status": "RESTOCKED",
    "quantity": "3.000",
    "unit": "PIECES",
    "restockedPantryItemId": "19"
  },
  "pantry": {
    "createdItem": true,
    "addedBatchId": "25",
    "addedQuantity": "4.000",
    "item": {
      "id": "19",
      "name": "Eggs",
      "totalQuantity": "4.000",
      "unit": "PIECES"
    }
  }
}
```

The existing Pantry response model is reused. Refresh Pantry and Quick/Monthly Shopping after success. The backend creates or adds a batch, records the restocked task before LOW_STOCK reconciliation, and commits all changes together. Do not separately call the Pantry create endpoint to restock the same purchase; that would bypass Shopping duplicate-restock protection.

## 7. Monthly Shopping API

### 7.1 Calendar rules

The seven-month navigation window is five previous calendar months, the current month and the next month, based on workspace timezone. For December 2026, July–December 2026 and January 2027 are accessible. Earlier months remain stored but are outside the visible window. The next month's plan can be prepared in advance. Missing plans are represented as empty views and are only persisted when a requirement is first added.

| Example plan | Activation | Deadline (exclusive) |
|---|---|---|
| December 2026 | 16 November 2026, 00:00 | 16 December 2026, 00:00 |
| January 2027 | 16 December 2026, 00:00 | 16 January 2027, 00:00 |

Dates are in the stored plan timezone, subject to the predecessor's stored deadline taking precedence. The 15th remains inclusive; closure occurs at the start of the 16th, not the start of the 15th. This supersedes the earlier month-end / first-day-of-month activation concept.

- `PLANNING`: eligible requirements may be added/edited/deleted; no purchasing actions.
- `ACTIVE`: eligible requirement management and purchasing actions permitted.
- `CLOSED`: read-only, no new requirements or monthly lifecycle actions; unfinished Shopping tasks have moved to Quick Shopping.
- An existing predecessor's stored deadline governs successor activation. If no predecessor exists, the successor timezone determines the fallback activation. When resolving a missing predecessor with an existing successor, inherit the successor's timezone to preserve the established boundary. Do not change stored deadlines retroactively.
- The default Monthly GET remains the current calendar month. After the 15th, the frontend should explicitly select the next month's ACTIVE plan using query parameters. This is a recommended UX, not a change to default API behavior.

### 7.2 GET `/api/shopping/monthly`

Optional query: `?year=2027&month=1` (supply both, or neither for current calendar month). Period outside navigation window is rejected. Example abbreviated `data` for an empty January plan while still in PLANNING on 5 December in Athens:

```json
{
  "workspaceId": "3",
  "workspaceMode": "PERSONAL",
  "role": null,
  "currentUserId": "3",
  "plan": {
    "id": null,
    "year": 2027,
    "month": 1,
    "timezone": "Europe/Athens",
    "deadlineAt": "2027-01-15T22:00:00.000Z",
    "status": "PLANNING",
    "closedAt": null,
    "exists": false,
    "canAddItem": true
  },
  "summary": {
    "totalItems": 0,
    "essentialCount": 0,
    "optionalCount": 0,
    "toBuyCount": 0,
    "claimedCount": 0,
    "purchasedCount": 0,
    "purchasedAwaitingPantryCount": 0,
    "restockedCount": 0,
    "rolledOverCount": 0
  },
  "sections": {
    "essential": [],
    "optional": []
  }
}
```

The actual response also contains `navigation` from `getMonthlyPlanWindow()`; the latest utility's exact serialized shape was not available for inspection. Bind it after checking the real response; do not invent a navigation field schema from this abbreviated example. Items in each section contain the monthly requirement data, linked task identity, lifecycle status and permissions as emitted by `serializeMonthlyPlanItem`. Use `wasRolledOver` to indicate transferred requirements. Closed views use historical snapshots rather than live task state. `purchasedCount = purchasedAwaitingPantryCount + restockedCount`, added in 50.9C. For closed plans all counts represent the closure snapshot, not purchases made later in Quick Shopping.

### 7.3 POST `/api/shopping/monthly/items`

```json
{
  "year": 2027,
  "month": 1,
  "name": "Rice",
  "quantity": "5.000",
  "unit": "PIECES",
  "priority": "ESSENTIAL",
  "notes": "Monthly requirement"
}
```

Expected 201, `data.workspaceId`, `planId`, `planStatus`, `item`. First requirement creates the parent plan if necessary. Create one monthly requirement and one linked Shopping task with `activeList: MONTHLY`, `source: MANUAL`, initial `TO_BUY`. PLANNING and ACTIVE accept additions, CLOSED does not. Use supported Pantry unit values; the example uses pieces rather than asserting an unverified weight-unit enum.

### 7.4 PATCH `/api/shopping/monthly/items/:itemId`

Here `itemId` is the monthly requirement ID. Example:

```json
{
  "priority": "OPTIONAL",
  "quantity": "3.000",
  "notes": null
}
```

Update eligible unclaimed requirement fields: name, quantity, unit, notes and priority. The linked Shopping task is synchronized for shared fields (priority remains on the monthly requirement). Response includes `changed` and refreshed monthly item. No editing after claim, purchase or closure. Admin can manage eligible items; members manage their own. The service checks plan window, state, task state and permissions.

### 7.5 DELETE `/api/shopping/monthly/items/:itemId`

No body. Deletes eligible monthly requirement and linked task in the same transaction. Intended result:

```json
{
  "workspaceId": "3",
  "planId": "12",
  "itemId": "34",
  "shoppingItemId": "56",
  "deleted": true
}
```

An empty stored plan may remain; automatic creation of empty successor plans is not required. Closed historical records are read-only.

## 8. Automatic closure and rollover

At the deadline, lock workspace and plan records, capture each requirement's closure snapshot, move eligible unfinished Shopping tasks to Quick, mark the parent CLOSED, then activate eligible existing successor plans. All changes are atomic. Both Essential and Optional requirements follow the later adopted rollover rule (the initial essential-only proposal is superseded).

| Status at closure | History | Live Shopping task |
|---|---|---|
| `TO_BUY` | Frozen TO_BUY | Move to QUICK |
| `CLAIMED` | Frozen CLAIMED and buyer | Move to QUICK; preserve assignment |
| `PURCHASED_AWAITING_PANTRY` | Frozen purchase status, buyer and timestamp | Move to QUICK; retain restock requirement |
| `RESTOCKED` | Frozen RESTOCKED | No transfer |

The transfer updates `activeList = QUICK`, `source = MONTHLY_ROLLOVER`, `rolledOverAt = processing time`. It does not insert a duplicate, change quantity or change Pantry stock. Original Shopping IDs and monthly links remain. Closure snapshot fields are `statusAtClosure`, `buyerAtClosure`, `purchasedAtClosure`. The plan records `closedAt` when processing actually occurs, which may be after the logical `deadlineAt`. After rollover, subsequent purchase/restock changes live task state without rewriting the historical snapshot.

### 8.1 Scheduler and request-time processing

- `src/jobs/monthlyPlan.job.js` starts after MySQL/Redis and HTTP startup; immediate cycle followed by a 60-second configurable delay after completion, with no overlapping cycles per process.
- Candidate workspace IDs are retrieved in bounded batches (100 by default); each workspace is processed in an independent transaction. Includes inactive personal workspaces and expired plans beyond the navigation window. A failed workspace can be retried later.
- `monthlyPlanRuntime.service.js` handles trusted scheduled execution and authorized Shopping request-time catch-up. Acquire workspace lock, capture one logical timestamp, process closure and activation before action. If an action rolls back completed transitions, attempt a fresh recovery transaction and retain the original error; recovery failure is logged and later retried. Household departure uses closure within its own transaction before claim release; rejected departure can roll back closure and rely on subsequent processing.
- Stop scheduler during graceful shutdown and drain active work before DB disconnection. Existing server timeout still applies.
- While backend is offline, no processing occurs. Startup/request catch-up recover overdue plans. This is not a hard real-time scheduler. Locks and conditional updates are designed to avoid duplicate rollover; contention/deadlocks may require retries and need live verification.

## 9. Integration with other modules

### 9.1 Recipes

`POST /api/recipes/:recipeId/shopping-list` (existing Recipes endpoint; no new synchronization endpoint). The Recipe Shopping service computes confirmed shortages from usable Pantry stock, consolidates compatible quantities, and writes RECIPE tasks to `shopping_items` via `recipeShopping.repository.js`. Quick Shopping's query is source-independent and returns these pending records automatically. The actual user response showed a RECIPE egg task with `sourceRecipeId: "52915"` in Quick Shopping, confirming cross-module visibility at least for that existing record.

Pending compatible recipe tasks count toward outstanding shortages; repeated requests should not duplicate already covered shortages. Claimed/purchased tasks must not be silently increased; return review outcomes when required by the existing Recipe policy. Restocked tasks do not count as outstanding. Unknown/non-comparable ingredients remain a review concern, not fabricated quantities. Completing cooking does **not** automatically deduct Pantry stock (user-approved); users update Pantry manually. New full Recipe→Shopping→Pantry E2E is outstanding.

### 9.2 Pantry and LOW_STOCK

Reconciliation uses the existing physical-stock calculation (including expired batches still present), distinct from expiry-aware usable Recipe stock. At/below a positive minimum, an automatic suggested quantity targets the minimum plus the configured unit step, bounded by maximum capacity; minimum zero disables replenishment. Above the minimum, eligible unclaimed automatic tasks are removed. Claimed and purchased tasks are preserved while shopping is in progress. At release, reconcile against current stock; delete an unnecessary task or recalculate its quantity. Resolve existing/recreated source product by identity. If the original product is absent, preserve the outstanding task rather than lose the replenishment requirement. This policy cannot distinguish all reasons for missing Pantry records.

### 9.3 Household membership

Leaving/removal obtains the workspace lock, processes monthly closure, checks pending restocks, captures claimed LOW_STOCK tasks, releases member claims, reconciles released automatic tasks, cancels invitations and removes membership. A member with pending purchased items must restock before departure. Closure snapshots precede claim release so historical buyer info is not lost. All changes occur within the same transaction. Household deletion is destructive and follows existing workspace data deletion order (Shopping tasks, monthly requirements, parent plans among related data). Account deletion and general post-onboarding timezone update are outside the current feature scope.

## 10. Error handling reference

Codes below are based on the supplied service implementations and expected Postman assertions. Not every controller/middleware error has been observed in a live response; verify current handlers for any additional codes.

| HTTP | Code | UI handling |
|---:|---|---|
| 400 | `VALIDATION_ERROR` | Show validation feedback; retain form |
| 400 | `WORKSPACE_ID_REQUIRED`, `INVALID_WORKSPACE_ID` | Correct active workspace header |
| 400 | `SHOPPING_BUYER_NOT_MEMBER` | Refresh household members |
| 400 | `MONTHLY_PLAN_OUTSIDE_WINDOW` | Refresh month navigation |
| 401 | `AUTHENTICATION_REQUIRED` (expected by tests) | Refresh token or authenticate again |
| 403 | `SHOPPING_HOUSEHOLD_ONLY` | Hide Household-only action in Personal |
| 403 | `SHOPPING_ADMIN_REQUIRED` | Disable assignment for regular member |
| 403 | `SHOPPING_ITEM_FORBIDDEN`, `MONTHLY_PLAN_ITEM_FORBIDDEN` | Refresh permissions; show rejection |
| 404 | `SHOPPING_ITEM_NOT_FOUND`, `MONTHLY_PLAN_ITEM_NOT_FOUND` | Refresh list/details |
| 409 | `WORKSPACE_CONTEXT_CHANGED` | Reload active workspace, clear old workspace state |
| 409 | `SHOPPING_ITEM_NOT_CLAIMABLE` | Item already claimed or no longer available |
| 409 | `SHOPPING_ITEM_NOT_CLAIMED` | Release no longer applicable |
| 409 | `SHOPPING_ITEM_NOT_PURCHASABLE` | Refresh lifecycle state |
| 409 | `SHOPPING_ITEM_NOT_RESTOCKABLE` | Refresh; never add stock separately |
| 409 | `SHOPPING_ITEM_CHANGED` | Concurrent change; reload before retry |
| 409 | `SHOPPING_RESTOCK_UNIT_MISMATCH` | Use original LOW_STOCK unit |
| 409 | `SHOPPING_RESTOCK_PRODUCT_UNAVAILABLE` | Resolve source product; do not substitute silently |
| 409 | `LOW_STOCK_TASK_CONFLICT` | Report data inconsistency; avoid duplicate writes |
| 409 | `MONTHLY_PLAN_NOT_ACTIVE` | Advance planning only; hide purchasing actions |
| 409 | `MONTHLY_PLAN_CLOSED` | Show read-only history; refresh Quick |
| 409 | `MONTHLY_PLAN_ITEM_NOT_MANAGEABLE` | Item is no longer editable/deletable |
| 409 | `MONTHLY_PLAN_CLOSURE_PENDING` | Retry retrieval after backend processing; defensive safeguard |
| 409 | `PENDING_RESTOCKS` | Complete purchased tasks before household departure |

For timeouts or unexpected 5xx responses, refresh state before retrying a mutation. A response timeout does not establish that the database rolled back. Do not auto-retry manual creation or restocking blindly. Use the server's current permission flags after every mutation.

## 11. Flutter implementation guide

The project design archive contains `UI-06/Shopping List.svg`, `UI-06A/Shopping Item Details.svg`, `UI-07/Monthly Shopping Plan.svg`, `UI-07A/Monthly Item Details.svg` and `Overlay/Assign Buyer.svg` under the final UI assets. Use the designs as visual references; apply the later approved Personal direct-purchase and monthly activation rules even if a prototype depicts an older workflow.

| Screen / interaction | API / implementation guidance |
|---|---|
| Quick Shopping | GET `/api/shopping/items`; render `toBuy`, `claimed`, `purchasedAwaitingPantry` |
| Add Quick item | POST `/api/shopping/items`; accept name, quantity, unit, notes |
| Shopping Item Details | GET `/api/shopping/items/:itemId`; use returned flags for actions |
| Edit / delete | PATCH / DELETE only when server permits |
| Assign Buyer overlay | Load current household members from existing Household API; submit selected `userId` via assign endpoint |
| Claim / release | Use lifecycle endpoints; update shared list; handle removal on LOW_STOCK release |
| Mark bought | Personal direct action, Household assigned buyer only; then show restock action |
| Add details and save to Pantry | Prefill planned data, allow actual quantity and applicable Pantry fields, submit restock endpoint once |
| Monthly Shopping Plan | GET `/api/shopping/monthly?year=...&month=...`; render essential/optional sections and counts |
| Monthly Item Details | Use linked task ID for lifecycle; monthly item ID for edit/delete |
| Closed month | Render snapshot values, disable all management and purchasing, show transferred indicator |
| Recipe Details | Existing Add Missing Ingredients to List endpoint; refresh Quick Shopping |

### 11.1 Frontend state and refresh

Use separate caches keyed by workspace and selected month. Invalidate these caches on workspace switch or household membership change. A successful mutation should refresh the affected list and item details, plus Pantry after restocking. A rollover may affect both Quick and Monthly lists; refresh both when opening a new month or receiving a conflict. For a closed month, never substitute live task status for snapshot status. Use server-provided `plan.status`, `plan.canAddItem`, item permissions and navigation. After the 15th, prefer explicitly selecting the next month's plan as the initial view when it is active; current-calendar-month GET still defaults to the current month.

Suggested client models (conceptual names, not generated Dart source): `ShoppingItem`, `ShoppingPermissions`, `ShoppingUserSummary`, `ShoppingListSummary`, `QuickShoppingResponse`, `MonthlyPlan`, `MonthlyPlanItem`, `MonthlyPlanSummary`, `MonthlyPlanResponse`, `ShoppingMutationResponse`, `RestockResponse`. Make optional relationships nullable. Include a distinct release-removal response case. Verify exact nested monthly serializer fields against a live response before implementing model mapping.

### 11.2 UX acceptance checklist

- Personal items never show claim or assign controls; Household items show only allowed actions.
- Source labels explain automatic/recommended tasks without implying they can be edited like manual tasks.
- Mark bought and restock are distinct actions; a bought task is not treated as Pantry inventory.
- Restock form shows planned quantity and allows actual quantity; count/package validation follows Pantry rules.
- Buyer and contributor are distinguished, and null relationships are handled.
- All pending sections update after a mutation; completed items disappear from the pending view.
- Monthly history displays five previous calendar months, current and next; the server decides availability.
- Planning view disables purchasing, active view permits eligible actions, closed view is read-only.
- Transferred monthly items continue in Quick Shopping; historical counts remain frozen.
- Combined purchased count includes awaiting-Pantry and restocked statuses.
- Action buttons are disabled during in-flight requests; conflicts trigger refresh rather than optimistic overwrite.
- Test real Household and rollover responses before treating the frontend mapping as finished.

## 12. Backend structure and database responsibilities

The following inventory records the files discussed in implementation. It is not a freshly generated directory listing of the current backend.

```text
src/
  config/
    shopping.config.js
    monthlyPlan.config.js
  controllers/
    shopping.controller.js
  routes/
    shopping.routes.js
  validators/
    shopping.validation.js
  models/
    shoppingItem.model.js
    monthlyPlan.model.js
    monthlyPlanItem.model.js
  repositories/
    shoppingItem.repository.js
    monthlyPlan.repository.js
    monthlyPlanItem.repository.js
    lowStockShopping.repository.js
    recipeShopping.repository.js
    workspace.repository.js
    workspaceData.repository.js
    pantryItem.repository.js
    pantryBatch.repository.js
  services/
    shopping.service.js
    shoppingLifecycle.service.js
    monthlyPlan.service.js
    monthlyPlanTiming.service.js
    monthlyPlanClosure.service.js
    monthlyPlanRuntime.service.js
    lowStockShopping.service.js
    recipeShopping.service.js
    pantry.service.js
    household.service.js
    workspaceAccess.service.js
  utils/
    shoppingItem.serializer.js
    monthlyPlanItem.serializer.js
    monthlyPlanCalendar.utils.js
    quantity.utils.js
    recipeShoppingPlan.utils.js
  jobs/
    monthlyPlan.job.js
  server.js
```

Monthly controllers/routes may be organized within the Shopping files; verify exact layout in the current repository. Important operations:

| Layer / file | Responsibility |
|---|---|
| `shoppingItem.repository.js` | Pending Quick retrieval, detail/lock, manual create/update/delete, conditional buyer/purchase/restock transitions, rollover update |
| `monthlyPlan.repository.js` | Parent plan lookup/create, expired/planning retrieval, candidate workspace discovery, mark active/closed |
| `monthlyPlanItem.repository.js` | Requirement lookup/create/update/delete, linked task operations, closure snapshot write |
| `shopping.service.js` | Quick CRUD with permissions and runtime catch-up |
| `shoppingLifecycle.service.js` | Shared claim/assign/release/purchase/restock business logic |
| `monthlyPlan.service.js` | Period selection, plan view, summaries, requirement management |
| `monthlyPlanTiming.service.js` | Effective plan status, predecessor deadline resolution |
| `monthlyPlanClosure.service.js` | Snapshot, transfer, close, activate within caller transaction |
| `monthlyPlanRuntime.service.js` | Trusted scheduler transactions, authorized request catch-up and recovery |
| `lowStockShopping.service.js` | Existing replenishment calculation, release reconciliation |
| `pantry.service.js` | `createPantryItemInTransaction` and inventory/batch persistence, before-reconcile hook |
| `household.service.js` | Departure closure and released task reconciliation |
| `monthlyPlan.job.js` / `server.js` | Non-overlapping periodic work, startup/shutdown |

### 12.1 Data relationships

```mermaid
erDiagram
    WORKSPACES ||--o{ MONTHLY_PLANS : contains
    WORKSPACES ||--o{ SHOPPING_ITEMS : owns
    MONTHLY_PLANS ||--o{ MONTHLY_PLAN_ITEMS : contains
    MONTHLY_PLAN_ITEMS o|--|| SHOPPING_ITEMS : links
```

The diagram illustrates the intended one-plan-to-many-requirements and one-linked-task-per-requirement design. Quick tasks not derived from a monthly requirement have no monthly link.

| Table | Responsibility / relevant fields |
|---|---|
| `monthly_plans` | Workspace, plan year/month, stored timezone, deadline, status, closed timestamp |
| `monthly_plan_items` | Product requirement, quantity/unit, priority, notes, contributor, closure status/buyer/purchase time |
| `shopping_items` | Live Shopping requirement, source, list, status, buyer, claim/purchase/restock/rollover times, Pantry/recipe/monthly links |
| `pantry_items`, `pantry_batches` | Actual inventory identity, quantity, package metadata, storage and expiry |
| `ingredients`, `ingredient_aliases` | Canonical ingredient matching; not a replacement for Pantry product identity |

The preceding schema review identified constraints on unique monthly periods, unique linked monthly task, workspace-consistent foreign keys, positive quantities, valid purchase/closure/rollover state and automatic LOW_STOCK uniqueness. No new migration was required by the implementation design. Actual schema names/constraints and deployment parity need to be verified against a current schema export before release.

### 12.2 Transaction boundaries

Workspace locks serialize relevant operations; repository-level locks and conditional updates guard record state. The closure engine requires an existing transaction and locked workspace. Restock uses the caller transaction, including task completion, batch addition and LOW_STOCK reconciliation. Do not start nested independent transactions for those operations. Errors must roll back all changes for that operation. Database-level locking and actual rollback behavior remain live integration test requirements.

## 13. Business rules and decision register

This section records the accessible final rules from the conversation. The earlier full SHOP-DD-001–161 register is not available for exact reconstruction; the consolidated rules below preserve the known substance without assigning fabricated original IDs. Reconcile this summary against the team's earlier decision register if available. Later decisions supersede earlier conflicting monthly rules.

| Earlier rule group | Final rule / interpretation |
|---|---|
| User approval — Personal lifecycle | Personal direct Mark bought, then Pantry restock; no claim/assign/release. Supersedes any earlier interpretation requiring claims in Personal mode. |
| User approval — Manual duplicate entries | Keep manual entries separate; preserve automatic duplicate rules. |
| User approval — Editing and deletion | Admin manages eligible items; members manage their own unclaimed manual items. |
| User approval — Monthly navigation | Show five previous months, current month and next month. |
| User approval — Monthly deadline | End on 15th inclusive; lock closed plans and transfer unbought items to Quick. |
| Later implementation — rollover | Both Essential and Optional unfinished items transfer; purchased-but-unrestocked items transfer too; restocked items stay as history. This supersedes the initial essential-only / month-end proposal. |
| User approval — Successor activation | Next month's purchasing becomes available on the 16th of the previous month, subject to stored predecessor deadline. |
| User approval — Cooking | No automatic Pantry consumption in Recipes. |
| SHOP-DD-161 (as referenced in Step 50.9C) | Combined monthly purchased count; implemented in 50.9C. |

### 13.1 Revised activation (50.8C.1)

| ID | Decision |
|---|---|
| SHOP-DD-162 | Monthly purchasing begins on the 16th of the previous month. |
| SHOP-DD-163 | Monthly purchasing ends after the 15th of the designated month. |
| SHOP-DD-164 | Earlier first-day-of-month activation requirement is superseded. |
| SHOP-DD-165 | Next month's plan supports purchasing immediately after previous plan's deadline. |
| SHOP-DD-166 | Existing predecessor's stored deadline determines successor activation. |
| SHOP-DD-167 | Without a predecessor, activation uses selected plan's timezone. |
| SHOP-DD-168 | Management and purchasing share the timing service. |
| SHOP-DD-169 | Seven-month navigation window remains unchanged. |
| SHOP-DD-170 | Personal and Household purchasing permissions follow revised activation period. |

### 13.2 Closure and rollover (50.8D)

| ID | Decision |
|---|---|
| SHOP-DD-171 | Every monthly requirement receives a historical closure snapshot. |
| SHOP-DD-172 | Closure snapshots are written once and not overwritten by rollover. |
| SHOP-DD-173 | TO_BUY monthly tasks transfer to Quick. |
| SHOP-DD-174 | CLAIMED tasks transfer with buyer preserved. |
| SHOP-DD-175 | Purchased-but-unrestocked tasks transfer with purchase status preserved. |
| SHOP-DD-176 | RESTOCKED tasks stay in history without transfer. |
| SHOP-DD-177 | Essential and Optional follow identical rollover rules. |
| SHOP-DD-178 | Preserve original Shopping task ID and monthly association. |
| SHOP-DD-179 | Transferred tasks use MONTHLY_ROLLOVER source. |
| SHOP-DD-180 | Closure records actual processing timestamps. |
| SHOP-DD-181 | Snapshots, transfer, closure and activation share one transaction. |
| SHOP-DD-182 | Expired plans processed in chronological deadline order. |
| SHOP-DD-183 | Recovery includes expired plans outside visible history window. |
| SHOP-DD-184 | Activate eligible existing successors after expired-plan processing. |
| SHOP-DD-185 | Automatic activation does not create missing plans. |
| SHOP-DD-186 | Missing/inconsistent linked records cause transactional failure, not silent data loss. |
| SHOP-DD-187 | Repeated closure processing does not duplicate tasks. |
| SHOP-DD-188 | Rollover does not modify Pantry inventory. |
| SHOP-DD-189 | Closure engine requires caller-owned transaction and workspace lock. |

### 13.3 Runtime and scheduling (50.8E)

| ID | Decision |
|---|---|
| SHOP-DD-190 | Automatic backend job processes monthly transitions. |
| SHOP-DD-191 | Job runs immediately at startup. |
| SHOP-DD-192 | Configurable 60-second delay after each completed cycle. |
| SHOP-DD-193 | Background cycles cannot overlap in one process. |
| SHOP-DD-194 | Workspaces discovered in bounded batches (default 100). |
| SHOP-DD-195 | Each scheduled workspace operation uses independent transaction. |
| SHOP-DD-196 | Failure in one workspace does not prevent processing others. |
| SHOP-DD-197 | Shopping requests process overdue transitions before requested operation. |
| SHOP-DD-198 | Request-time processing retains workspace authorization. |
| SHOP-DD-199 | Each Shopping operation uses a timestamp captured under workspace lock. |
| SHOP-DD-200 | Rejected mutations can trigger separate closure recovery after rollback. |
| SHOP-DD-201 | Household member departure processes closure before claim release. |
| SHOP-DD-202 | Household departure acquires shared workspace lock. |
| SHOP-DD-203 | Missing predecessor inherits existing successor timezone for deadline resolution. |
| SHOP-DD-204 | Background processing stops before database disconnection. |
| SHOP-DD-205 | Failed background operations retried in later cycles. |
| SHOP-DD-206 | Scheduler is internal, without public HTTP endpoint. |
| SHOP-DD-207 | Inactive personal workspaces remain eligible for automatic rollover. |
| SHOP-DD-208 | No external scheduling dependency introduced. |

Implementation corrections in this stage: missing release `userId` argument; missing lifecycle `now` arguments and timestamps; Household departure closure integration; server job startup and shutdown; duplicate imports in `shopping.validation.js`. User startup and shutdown logs confirm successful initialization and clean shutdown after fixes, not actual deadline processing.

### 13.4 LOW_STOCK release reconciliation (50.9A)

| ID | Decision |
|---|---|
| SHOP-DD-209 | Released LOW_STOCK tasks reconciled with current inventory. |
| SHOP-DD-210 | Remove unnecessary automatic tasks on release. |
| SHOP-DD-211 | Recalculate quantity of remaining automatic tasks. |
| SHOP-DD-212 | Preserve original Pantry product identity. |
| SHOP-DD-213 | Resolve deleted-and-recreated Pantry products by stored identity. |
| SHOP-DD-214 | Retain outstanding automatic task when original product absent. |
| SHOP-DD-215 | Household departure reconciles released automatic tasks. |
| SHOP-DD-216 | Claim release and reconciliation execute atomically. |
| SHOP-DD-217 | Release response can return `removed: true`, `item: null`. |
| SHOP-DD-218 | Manual, Recipe and Monthly tasks unaffected by automatic stock reconciliation. |
| SHOP-DD-219 | Reuse existing Pantry quantity calculation. |

### 13.5 Recipe and Pantry integration (50.9B)

| ID | Decision |
|---|---|
| SHOP-DD-220 | Recipe-generated tasks use shared Quick lifecycle. |
| SHOP-DD-221 | Preserve Recipe-specific duplicate prevention. |
| SHOP-DD-222 | Shopping requirements from different sources stay separate. |
| SHOP-DD-223 | Recipe availability uses actual usable Pantry quantities, not Shopping quantities. |
| SHOP-DD-224 | Restocking preserves original planned Shopping quantity. |
| SHOP-DD-225 | Recipe restocking uses existing Pantry LOW_STOCK reconciliation. |
| SHOP-DD-226 | Expiry-aware Recipe stock remains separate from physical minimum-stock calculation. |
| SHOP-DD-227 | Completing cooking does not automatically consume Pantry stock. |
| SHOP-DD-228 | No redundant Recipe-to-Shopping synchronization endpoint. |

### 13.6 Final consistency review (50.9C)

| ID | Decision |
|---|---|
| SHOP-DD-229 | Monthly summary exposes combined `purchasedCount`. |
| SHOP-DD-230 | Awaiting-Pantry and restocked requirements count as purchased. |
| SHOP-DD-231 | Closed-plan purchased counts use historical snapshots. |
| SHOP-DD-232 | Existing database constraints retained without migration. |
| SHOP-DD-233 | Household deletion retains existing workspace-data deletion order. |
| SHOP-DD-234 | Account deletion integration deferred until feature exists. |
| SHOP-DD-235 | Existing workspace timezone management remains unchanged. |

## 14. Verification and testing handover

### 14.1 Evidence ledger

| Verification | Result | Evidence / limitation |
|---|---|---|
| Backend startup | Passed | User console: MySQL, Redis, monthly job and server on port 5000 |
| Graceful shutdown | Passed | User console: job stopped, MySQL and Redis closed, server shutdown completed |
| Personal Quick Shopping (50.10A) | User-confirmed passed | All 40 collection requests reported successful; individual runner export not available |
| Quick visibility of Recipe and LOW_STOCK sources | Observed | Actual workspace 3 response contained one task of each source, both TO_BUY |
| Household Postman collection | 42 requests present | Actual collection parsed and inspected during handover |
| Household embedded JavaScript | 82/82 syntax checks passed | `node --check` run on every available event script in this session; no live execution |
| Household environment | Valid JSON | Parsed; expected five variables present |
| Isolated logic checks | Previously reported 35/35 | Earlier conversation reported 12 lifecycle, 9 calendar, 8 rollover and 6 LOW_STOCK checks using reconstructed logic; executable harness/results not available for independent reproduction here |
| Household / LOW_STOCK / Recipe / Monthly / regression live tests | Outstanding | No connection to user backend or current database in this environment |

Syntax checks do not prove API correctness. Do not add syntax counts to live test counts or mark 50.10B–G as passed based on isolated tests. No release certification is implied.

### 14.2 Step 50.10A — Personal Quick Shopping (reported complete)

Collection used: `MISE_Shopping_50.10A.postman_collection.json`, environment `MISE_Shopping_E2E_Local.postman_environment.json` (previously delivered; not independently reopened for this handover). Folder 01 comprised nine health/access/read checks; Folder 02 comprised 31 Personal Quick tests. Tested guards, validation, separate manual duplicates, detail, edit/no-op/delete, rejection of Personal claim/assign/release, direct purchase, no Pantry change until restock, planned versus actual quantity, hidden completed tasks and duplicate-restock protection. The prior leftover test Pantry/Recipe/LOW_STOCK fixtures caused initial guard failures; the user cleaned the disposable workspace and subsequently confirmed all tests successful. Do not use direct SQL cleanup for real user records.

### 14.3 Step 50.10B — Household Shopping (ready to run)

Available collection: `MISE_Shopping_50.10B.postman_collection.json` and `MISE_Shopping_Household_Local.postman_environment.json`.

Variables: `baseUrl`, `adminAccessToken`, `memberAccessToken`, `householdWorkspaceId`, `enableFixtureWrites`. Use two verified accounts in one disposable household, distinct ADMIN and MEMBER. Set fixture writes true only for the test run. Collection switches authentication and captures IDs automatically; unique fixtures avoid needing an empty workspace. Run once in Collection Runner, stop on first failure, and do not rerun blindly after partial writes. It leaves one completed fixture and one four-piece Pantry batch. Reset `enableFixtureWrites` to false after testing.

| # | Actor / request | Expected HTTP |
|---:|---|---:|
| 01 | Admin — Guard: household administrator | 200 |
| 02 | Member — Guard: same household, distinct member | 200 |
| 03 | Admin — Guard: isolated fixture name in Pantry | 200 |
| 04 | Admin — Create admin requirement | 201 |
| 05 | Member — Create member requirement | 201 |
| 06 | Member — Create member deletion fixture | 201 |
| 07 | Member — View shared requirements | 200 |
| 08 | Member — Reject editing admin item | 403 |
| 09 | Member — Reject deleting admin item | 403 |
| 10 | Member — Edit own requirement | 200 |
| 11 | Admin — Edit another member requirement | 200 |
| 12 | Admin — Delete another member unclaimed fixture | 200 |
| 13 | Member — Deleted fixture not found | 404 |
| 14 | Member — Reject direct purchase without claim | 409 |
| 15 | Member — Reject member assignment | 403 |
| 16 | Member — Self-claim admin requirement | 200 |
| 17 | Admin — Reject second claim | 409 |
| 18 | Admin — Reject overwriting existing assignment | 409 |
| 19 | Admin — Reject editing claimed item | 409 |
| 20 | Admin — Reject deleting claimed item | 409 |
| 21 | Admin — Reject purchase by nonbuyer admin | 403 |
| 22 | Member — Buyer releases own claim | 200 |
| 23 | Admin — Admin assigns requirement to self | 200 |
| 24 | Member — Reject release of another buyer claim | 403 |
| 25 | Admin — Admin releases own claim | 200 |
| 26 | Admin — Admin assigns to member | 200 |
| 27 | Admin — Admin releases another buyer claim | 200 |
| 28 | Admin — Admin reassigns to member | 200 |
| 29 | Member — Buyer sees purchase permission | 200 |
| 30 | Member — Reject restock before purchase | 409 |
| 31 | Member — Buyer marks bought | 200 |
| 32 | Admin — Purchase did not change shared Pantry | 200 |
| 33 | Member — Reject duplicate purchase | 409 |
| 34 | Admin — Reject nonbuyer admin restock | 403 |
| 35 | Member — Failed restock did not add stock | 200 |
| 36 | Member — Buyer restocks actual quantity | 200 |
| 37 | Member — Reject duplicate restock | 409 |
| 38 | Admin — Admin sees completed item details | 200 |
| 39 | Admin — Completed task absent from pending list | 200 |
| 40 | Member — Member deletes own remaining unclaimed fixture | 200 |
| 41 | Member — Verify all test tasks absent from pending list | 200 |
| 42 | Admin — Final shared Pantry invariant | 200 |

### 14.4 Remaining live acceptance tests (all pending)

| Stage | Required scenarios |
|---|---|
| 50.10C — LOW_STOCK | Release while stock remains low; quantity recalculated after partial top-up; remove after sufficient stock or disabled threshold; absent original item retained; recreated identity resolved; release manual/Recipe/monthly unchanged; member leave/removal releases and reconciles claims; pending restocks block departure. |
| 50.10D — Recipes | Add confirmed shortage; list RECIPE task; repeat without duplicates; Personal and Household purchasing; restock actual quantity; recalculate recipe availability; remove unnecessary unclaimed LOW_STOCK; preserve claimed LOW_STOCK; verify separate sources; expired stock excluded from Recipe usable stock; concurrent requests; workspace isolation; failed restock rollback. |
| 50.10E — Monthly | Seven-month navigation and invalid periods; missing plan empty view; lazy creation; priority groups; add/edit/no-op/delete; Household ownership/admin; planning-only actions; Personal direct purchase and Household assigned purchase in ACTIVE; restock; purchasedCount; reject unavailable/closed operations. |
| 50.10F — Rollover | All four task states and both priorities; preserve IDs/buyers/timestamps; transfer only unfinished; next existing plan activates, no empty successor created; immutable history after Quick purchase/restock; multiple expired plans including outside window; no duplicates on rerun; simultaneous processing; transactional rollback on failure; empty stored plan; no Pantry change; startup/request catch-up; rejected mutation recovery; member departure after cutoff. |
| 50.10G — Regression | Authentication, workspace isolation, invalid bodies and identifiers, stale permissions, concurrent claim/purchase/restock, deadlock/retry behavior, Household deletion, existing Pantry and Recipe behavior. |

For cutoff tests, use a dedicated test database and controlled clock/fixtures. Do not change the system clock or manipulate real users' deadlines. Use the closure service's injectable `now` argument in a test harness under a workspace transaction; actual scheduler and request-time tests require a controlled integration setup. For an Athens example, December deadline is `2026-12-15T22:00:00.000Z` (16 December 00:00 local). Test just before, exactly at, and just after the boundary. Include timezone/year transition cases and predecessor deadline precedence. Confirm original state and rollback by database reads, not only HTTP responses.

## 15. Known limitations and release gates

1. Current backend ZIP and schema unavailable for full independent inspection; exact validators, monthly navigation shape, monthly serializer nested fields, route/controller layouts and all error messages need confirmation against current source/live responses.
2. Full live E2E tests 50.10B–G outstanding. Isolated checks cannot establish Sequelize/MySQL constraints, authorization or rollback. The 42-request collection has not been run against the live Household backend in this session.
3. Scheduling depends on a running backend; actual processing can lag logical deadline. Request catch-up and startup recovery are designed to handle this; test concurrent jobs and deadlocks.
4. LOW_STOCK uses physical stock including expired batches; Recipes use usable stock. Automatic and explicit task sources may overlap. No cross-source deduplication.
5. No direct manual deletion of generated tasks. No automatic cooking consumption or generic purchase undo. Absent Pantry product replenishment is conservatively retained.
6. Closed monthly history is read-only within existing workspace lifetime. Household deletion removes workspace data; future account deletion needs separate policy for historical user references.
7. Complete SHOP-DD-001–161 mapping is not recoverable from the available context. Earlier rule groups are consolidated, with the exact available later decision IDs reproduced. This is not a substitute for an archived full register if the team has one.

**Release gate:** do not represent the Shopping module as fully tested until remaining integration scenarios pass and any discovered issues are fixed. Frontend development may proceed with this handover while tests are pending, subject to API confirmation. Mark open issues in the development PR.

## 16. GitHub handover — Step 50.12 (next)

Project repository: `https://github.com/VPranav-lab/MISE` (user-provided URL; branch state not checked in this document). Continue using the backend branch for backend changes. Place this Markdown document in the team's agreed documentation folder (suggested: `docs/MISE_Shopping_Module_API_and_Development_Handover.md`). Include Postman fixtures if the team stores them in version control; never include active JWTs, passwords, `.env`, or generated database contents. Environment templates should contain empty token values and fixture writes disabled.

Suggested commit message:

```text
feat(shopping): implement quick and monthly shopping workflows
```

Suggested PR title: `Implement Shopping module — Quick, Household and Monthly workflows`.

PR summary: manual Quick CRUD, Personal direct purchasing, Household buyer coordination, transactional restock, LOW_STOCK and Recipe integration, monthly planning/activation/closure/rollover, scheduler, and API handover. Testing section must state that Personal E2E passed, startup/shutdown passed, isolated checks were reported, Household collection scripts syntax-checked, and remaining live E2E are pending. A draft PR to `develop` is appropriate for teammate review and early Flutter integration. Merge only after required checks/review and agreement with the team. Do not merge directly into `main` merely because implementation is finished; `main` should contain a reviewed release-ready integration.

---

**Handover conclusion:** Shopping implementation has been reported complete, with Personal Quick Shopping and server lifecycle verified by the user. This document consolidates the implemented API, rules and remaining test obligations for the Flutter and backend teams. Full live integration verification is still required.
