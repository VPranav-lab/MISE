# MISE — Household and Workspace API

**Project:** MISE — Smart Pantry & Cooking  
**Deliverable:** D3 · Backend / Flutter integration  
**Version:** 1.0 · 1 December 2026  
**Status:** 44/44 single-account Postman requests passed (reported by backend developer). Multi-user, populated-data deletion and concurrency tests remain pending.

## 1. Connecting to the backend

| Environment | Base URL |
|---|---|
| Backend computer / Postman | `http://localhost:5000` |
| Standard Android Studio emulator | `http://10.0.2.2:5000` |
| Physical Android device on same LAN | `http://<backend-computer-LAN-IP>:5000` |
| Deployed backend | HTTPS URL to be supplied later |

Start the backend, MySQL and Redis. The physical device needs network reachability; debug Android builds may need development-only cleartext HTTP configuration and internet permission. Use HTTPS in production. Never disable certificate verification.

All 18 endpoints below require `Authorization: Bearer <accessToken>`. JSON requests use `Content-Type: application/json`. Responses use `Cache-Control: no-store`. The existing `MISE_Authentication_API.md` remains the reference for obtaining and refreshing tokens. No authentication endpoint or response contract has been changed.

## 2. Response conventions

Success:

```json
{
  "success": true,
  "message": "Operation completed successfully",
  "data": {}
}
```

Failure:

```json
{
  "success": false,
  "message": "Household administrator permission is required",
  "error": { "code": "ADMIN_PERMISSION_REQUIRED" }
}
```

Use HTTP status and `error.code` for logic, not the English message. `error.details` may be present. IDs are decimal strings (unsigned BIGINT); never convert them to floating-point values. Dates are ISO 8601 timestamps. Examples are illustrative. Endpoint response examples below show the **contents of `data`**, not the whole response envelope.

## 3. Endpoint overview

All endpoints require a verified authenticated account. “Before onboarding” means accessible without completed onboarding, subject to the endpoint's business rules.

| Method | Path | Access | Success |
|---|---|---|---:|
| GET | `/api/workspaces/context` | Before onboarding allowed | 200 |
| POST | `/api/workspaces/onboarding/personal` | No household membership | 200 |
| POST | `/api/households` | No household membership | 201 |
| POST | `/api/households/join` | No household membership | 200 |
| GET | `/api/households/invitations/received` | No household membership | 200 |
| POST | `/api/households/invitations/:invitationId/accept` | Recipient without household membership | 200 |
| POST | `/api/households/invitations/:invitationId/decline` | Recipient without household membership | 200 |
| GET | `/api/households/current` | ADMIN / MEMBER | 200 |
| PATCH | `/api/households/current` | ADMIN | 200 |
| DELETE | `/api/households/current` | ADMIN | 200 |
| GET | `/api/households/current/members` | ADMIN / MEMBER | 200 |
| DELETE | `/api/households/current/members/:userId` | ADMIN | 200 |
| POST | `/api/households/current/leave` | MEMBER | 200 |
| POST | `/api/households/current/transfer-admin` | ADMIN | 200 |
| GET | `/api/households/current/invitation-code` | ADMIN / MEMBER | 200 |
| POST | `/api/households/current/invitation-code/regenerate` | ADMIN | 200 |
| POST | `/api/households/current/invitations` | ADMIN / MEMBER | 201 |
| GET | `/api/households/current/invitations` | ADMIN / MEMBER | 200 |

Current-household endpoints require completed onboarding. Household creation, joining, receiving and responding to invitations can occur during onboarding or after Personal Use has been selected.

## 4. Workspace and onboarding endpoints

### 4.1 Get active workspace context

`GET /api/workspaces/context` — no body.

Before onboarding (200):

```json
{
  "onboardingCompleted": false,
  "nextScreen": "ONBOARDING",
  "workspace": null
}
```

Personal mode (200):

```json
{
  "onboardingCompleted": true,
  "nextScreen": "MAIN_APP",
  "workspace": {
    "id": "3",
    "mode": "PERSONAL",
    "timezone": "Europe/Athens",
    "household": null
  }
}
```

Household mode (200):

```json
{
  "onboardingCompleted": true,
  "nextScreen": "MAIN_APP",
  "workspace": {
    "id": "10",
    "mode": "HOUSEHOLD",
    "timezone": "Europe/Athens",
    "household": { "id": "2", "name": "My Family", "role": "MEMBER" }
  }
}
```

The household role is `ADMIN` or `MEMBER`. The workspace ID is not the household ID. Context is the authoritative navigation source. The authentication response can contain a personal workspace before onboarding is completed; do not use that as evidence of onboarding completion.

### 4.2 Select Personal Use

`POST /api/workspaces/onboarding/personal`

```json
{ "timezone": "Europe/Athens" }
```

Timezone is optional (send `{}` for UTC default). Use a valid named timezone accepted by the backend, preferably an IANA timezone. Returns the personal context from 4.1 (200). The personal workspace already exists from registration. Repeated requests preserve its timezone and onboarding timestamp; household members cannot use this endpoint to switch directly to personal mode (409 `ALREADY_IN_HOUSEHOLD`). Received invitations remain pending.

## 5. Household creation and joining

### 5.1 Create household

`POST /api/households`

```json
{ "name": "My Family", "timezone": "Europe/Athens" }
```

Name is mandatory, trimmed, 1–100 characters. Timezone is optional and defaults to the existing personal workspace timezone. Names need not be unique. Do not submit a role, user ID or workspace ID. The server creates a shared workspace, assigns the authenticated creator ADMIN, cancels outstanding received invitations and completes onboarding in a transaction. The personal workspace is retained.

201 data:

```json
{
  "onboardingCompleted": true,
  "nextScreen": "MAIN_APP",
  "workspace": {
    "id": "10", "mode": "HOUSEHOLD", "timezone": "Europe/Athens",
    "household": { "id": "2", "name": "My Family", "role": "ADMIN" }
  },
  "invitationCode": "aB7kP2mX9qR4tY6z"
}
```

Existing household membership: 409 `ALREADY_IN_HOUSEHOLD`.

### 5.2 Join using a household code

`POST /api/households/join`

```json
{ "invitationCode": "aB7kP2mX9qR4tY6z", "timezone": "Europe/Athens" }
```

Code: exactly 16 case-sensitive URL-safe characters (`A-Z`, `a-z`, `0-9`, `_`, `-`). Timezone is optional and only initializes the personal workspace during first-time onboarding; otherwise the existing personal timezone is retained. If omitted during first-time onboarding, use the household timezone. The household timezone does not change.

200 data: household context from 4.1, with role `MEMBER`. If a matching pending username invitation exists, mark it ACCEPTED; otherwise do not create an invitation record. Cancel other pending received invitations. Invalid, old or deleted code: 404 `INVALID_INVITATION_CODE`; malformed code: 400 `VALIDATION_ERROR`; already a household member: 409 `ALREADY_IN_HOUSEHOLD`.

## 6. Username-based invitations

Only verified users without household membership may receive invitations, including users still in onboarding. Both ADMIN and MEMBER may send invitations and see all pending invitations sent by their household. No self-invites or duplicate pending invites for the same household and recipient. Multiple households may invite the same eligible recipient. These invitations have no automatic expiration or push delivery in this implementation; retrieve the list when opening the screen.

### 6.1 Send invitation

`POST /api/households/current/invitations`

```json
{ "username": "sam_wilson" }
```

Username: 3–30 letters, digits or underscores, trimmed. The server derives the household and sender from authentication, not the client.

201 data:

```json
{
  "id": "21",
  "household": { "id": "2", "name": "My Family" },
  "inviter": { "id": "1", "username": "alex_morgan", "firstName": "Alex", "lastName": "Morgan" },
  "invitee": { "id": "3", "username": "sam_wilson", "firstName": "Sam", "lastName": "Wilson" },
  "status": "PENDING",
  "createdAt": "2026-12-01T12:00:00.000Z"
}
```

Possible errors: `USER_NOT_FOUND` (404, unknown or unverified), `CANNOT_INVITE_SELF` (400), `INVITEE_ALREADY_IN_HOUSEHOLD` (409), `INVITATION_ALREADY_EXISTS` (409). Rate limit: 20 requests per authenticated user per hour, including failed attempts.

### 6.2 List sent invitations

`GET /api/households/current/invitations` — no body.

200 data:

```json
{
  "household": { "id": "2", "name": "My Family" },
  "invitations": [
    {
      "id": "21",
      "inviter": { "id": "1", "username": "alex_morgan", "firstName": "Alex", "lastName": "Morgan" },
      "invitee": { "id": "3", "username": "sam_wilson", "firstName": "Sam", "lastName": "Wilson" },
      "status": "PENDING",
      "createdAt": "2026-12-01T12:00:00.000Z"
    }
  ]
}
```

Household-wide, not limited to invitations sent by the current user. Empty list: `invitations: []`. Only pending records are returned.

### 6.3 List received invitations

`GET /api/households/invitations/received` — no body.

200 data:

```json
{
  "invitations": [
    {
      "id": "21",
      "household": { "id": "2", "name": "My Family" },
      "inviter": { "id": "1", "username": "alex_morgan", "firstName": "Alex", "lastName": "Morgan" },
      "status": "PENDING",
      "createdAt": "2026-12-01T12:00:00.000Z"
    }
  ]
}
```

Empty list: `invitations: []`. Household members receive 403 `ALREADY_IN_HOUSEHOLD`.

### 6.4 Accept invitation

`POST /api/households/invitations/21/accept`

```json
{ "timezone": "Europe/Athens" }
```

Timezone optional; `{}` is valid. The same personal-timezone rules as code joining apply. Returns household context from 4.1 with role `MEMBER` (200). Only the actual recipient can accept. The server marks the invitation ACCEPTED, cancels remaining pending invitations, activates household mode and completes onboarding. Invalid ID/other recipient: 404 `INVITATION_NOT_FOUND`; terminal state: 409 `INVITATION_NOT_PENDING`; existing membership: 409 `ALREADY_IN_HOUSEHOLD`.

### 6.5 Decline invitation

`POST /api/households/invitations/21/decline` — no body.

200 data:

```json
{ "invitationId": "21", "status": "DECLINED" }
```

Same ownership and pending-state checks as acceptance. Declining does not change workspace or onboarding. Invitation statuses: `PENDING`, `ACCEPTED`, `DECLINED`, `CANCELLED`. There is no separate manual cancellation endpoint in this version. Pending received invitations are automatically cancelled when joining or creating a household; pending invitations sent by a departing member are cancelled on departure/removal.

## 7. Household details and invitation code

### 7.1 Retrieve current household

`GET /api/households/current` — no body.

200 data:

```json
{
  "id": "2", "name": "My Family", "workspaceId": "10", "timezone": "Europe/Athens",
  "role": "ADMIN", "memberCount": 2,
  "createdAt": "2026-12-01T12:00:00.000Z",
  "updatedAt": "2026-12-01T12:00:00.000Z"
}
```

### 7.2 List current household members

`GET /api/households/current/members` — no body.

200 data:

```json
{
  "householdId": "2", "memberCount": 2,
  "members": [
    { "id": "8", "userId": "1", "username": "alex_morgan", "firstName": "Alex", "lastName": "Morgan", "role": "ADMIN", "joinedAt": "2026-12-01T12:00:00.000Z", "isCurrentUser": true },
    { "id": "9", "userId": "3", "username": "sam_wilson", "firstName": "Sam", "lastName": "Wilson", "role": "MEMBER", "joinedAt": "2026-12-01T12:30:00.000Z", "isCurrentUser": false }
  ]
}
```

`id` is the membership record ID; use `userId` for remove/transfer requests. Use `isCurrentUser` for the “You” label. Private email addresses, phone numbers and password hashes are not returned.

### 7.3 Rename household

`PATCH /api/households/current`

```json
{ "name": "Our New Household" }
```

ADMIN only; same name validation as creation.

200 data:

```json
{ "id": "2", "name": "Our New Household" }
```

Refresh household/context labels. All data and memberships remain unchanged.

### 7.4 Retrieve invitation code

`GET /api/households/current/invitation-code` — no body.

200 data:

```json
{
  "householdId": "2", "householdName": "My Family",
  "invitationCode": "aB7kP2mX9qR4tY6z", "updatedAt": "2026-12-01T12:00:00.000Z"
}
```

Both ADMIN and MEMBER may retrieve/share the code. Treat it as a join credential; do not log it or expose it to nonmembers.

### 7.5 Regenerate invitation code

`POST /api/households/current/invitation-code/regenerate` — no body, ADMIN only.

200 data: same shape as 7.4 with a new code and updated timestamp. Old code stops working for subsequent joins. Existing members and username-based invitations are unaffected. Codes are reusable until regenerated or the household is deleted.

## 8. Membership lifecycle

### 8.1 Leave household

`POST /api/households/current/leave` — no body.

200 data:

```json
{
  "leftHousehold": true, "previousHouseholdId": "2",
  "onboardingCompleted": true, "nextScreen": "MAIN_APP",
  "workspace": { "id": "3", "mode": "PERSONAL", "timezone": "Europe/Athens", "household": null }
}
```

MEMBER only. ADMIN must first transfer administration or explicitly delete the household if appropriate (409 `ADMIN_CANNOT_LEAVE`). Claimed, unpurchased shopping tasks return to TO_BUY. Purchased items awaiting pantry restocking block departure (409 `PENDING_RESTOCKS`, details may contain `pendingRestocks`). Other household members and shared data remain. Personal data is retained. Departure does not reset onboarding.

### 8.2 Remove member

`DELETE /api/households/current/members/3` — no body.

ADMIN only. Path parameter is the user's ID, not membership ID. Cannot remove self or an administrator. Same shopping claim and pending-restock rules as leaving.

200 data:

```json
{ "removed": true, "householdId": "2", "userId": "3" }
```

The removed user retains their account/session and returns to personal mode when fetching context. The administrator remains in household mode. Refresh member list and sent invitations.

### 8.3 Transfer administration

`POST /api/households/current/transfer-admin`

```json
{ "userId": "3" }
```

ADMIN only; target must be another current MEMBER. Exactly one administrator is preserved by the service transaction. Both users remain members. The responsible workspace owner reference moves to the new administrator.

200 data:

```json
{
  "transferred": true, "householdId": "2",
  "previousAdmin": { "userId": "1", "role": "MEMBER" },
  "newAdmin": { "userId": "3", "role": "ADMIN" }
}
```

Refresh context and member list. The previous administrator must immediately lose access to administrative controls. The server enforces the new role independently of the UI.

### 8.4 Delete household

`DELETE /api/households/current`

```json
{ "confirm": true }
```

ADMIN only. Explicit confirmation is mandatory. Send JSON with the DELETE request. Display a destructive confirmation dialog explaining that shared pantry, shopping lists, monthly plans, alerts and household memberships/invitations will be permanently removed. All affected members return to their personal workspace; their accounts and personal data are preserved. No undo is implemented.

200 data:

```json
{
  "deleted": true, "householdId": "2", "affectedMembers": 2,
  "onboardingCompleted": true, "nextScreen": "MAIN_APP",
  "workspace": { "id": "1", "mode": "PERSONAL", "timezone": "Europe/Athens", "household": null }
}
```

Clear cached household data and refresh workspace context after success. Populated-data deletion still needs runtime verification before relying on it with real data.

## 9. Permissions matrix

| Operation | Personal / no household | ADMIN | MEMBER |
|---|:---:|:---:|:---:|
| Select Personal Use | Yes | No | No |
| Create or join household | Yes | No | No |
| Receive / accept / decline invitations | Yes | No | No |
| View household and members | No | Yes | Yes |
| Send and view household-wide pending invitations | No | Yes | Yes |
| Read/share invitation code | No | Yes | Yes |
| Rename / regenerate code | No | Yes | No |
| Remove another member | No | Yes | No |
| Transfer administration | No | Yes | No |
| Leave | N/A | Transfer first, or delete | Yes, subject to restocks |
| Delete household | No | Yes | No |

## 10. Flutter navigation and state management

1. After email verification, login or session restoration, call `GET /api/workspaces/context` using the access token. Follow `nextScreen` from this endpoint, not the legacy authentication response.
2. If `ONBOARDING`, do not render the main tab navigator. Show Personal Use, Create Household or Join Household (code and received invitations). Invalid requests or declining invitations must not unlock the tabs.
3. On successful selection/creation/join, store the returned context and enter the main app. Keep Pantry, Recipes, List and Home inaccessible before completion. Onboarding remains completed on subsequent logins and devices.
4. Refresh context on app resume, after membership changes, and when household permissions fail. Re-read relevant lists after sending, accepting or declining invitations. No real-time membership or invitation push channel is implemented.
5. Store authenticated tokens securely, not passwords. Handle token expiration through existing `/api/auth/refresh` logic. Avoid concurrent refresh requests because refresh tokens rotate. On logout or unrecoverable authentication failure clear local session and workspace data.
6. Key local caches by authenticated user and workspace ID. On workspace change, clear prior workspace data and pending UI state, cancel/ignore stale responses, and reload the active workspace. Do not automatically replay a write against a different workspace.
7. Treat the role from context/current household as UI guidance only; backend permission checks are authoritative. On 403, refresh context before deciding which controls to display.
8. Existing current-household endpoints resolve the current membership on the server; they do not require `X-Workspace-Id`. The client should discard stale household screens after a membership change and request fresh confirmation before destructive actions.

## 11. Future workspace-dependent APIs

Future Pantry, Shopping, Monthly Plans, workspace Alerts and pantry-based recipe recommendations will require:

```http
Authorization: Bearer <accessToken>
X-Workspace-Id: <active workspace.id>
```

The header is an expected-context value, not authorization proof. The backend independently resolves the current membership and workspace. Its transactional service helper must be used with workspace-scoped repository queries. The current 18 endpoints do **not** require this header. The middleware is not yet mounted on public data routes.

Missing header: 400 `WORKSPACE_ID_REQUIRED`; invalid header: 400 `INVALID_WORKSPACE_ID`; mismatched workspace: 409 `WORKSPACE_CONTEXT_CHANGED`. On mismatch clear stale data, refresh context and reload. Never silently retry an old mutation in the new workspace. This header contract is for upcoming data APIs, not an assertion those endpoints exist today.

## 12. Errors and limits

| HTTP | Code | Handling |
|---:|---|---|
| 400 | `VALIDATION_ERROR` | Show field-specific validation details if supplied |
| 400 | `CANNOT_INVITE_SELF` | Explain self-invitation is prohibited |
| 400 | `CANNOT_REMOVE_SELF` | Use leave or transfer workflow |
| 400 | `ALREADY_ADMIN` | Choose another member |
| 401 | `AUTHENTICATION_REQUIRED`, `UNAUTHORIZED` or existing auth/session error | Follow existing authentication refresh/login handling |
| 403 | `ONBOARDING_REQUIRED` | Fetch context; show onboarding |
| 403 | `HOUSEHOLD_MEMBERSHIP_REQUIRED`, `HOUSEHOLD_ACCESS_REQUIRED` | Refresh context; disable household-only actions |
| 403 | `ADMIN_PERMISSION_REQUIRED` | Refresh role and disable admin controls |
| 403 | `ALREADY_IN_HOUSEHOLD` | Received-invitations list unavailable |
| 404 | `USER_NOT_FOUND` | Check recipient username/eligibility |
| 404 | `HOUSEHOLD_NOT_FOUND` | Refresh context |
| 404 | `INVALID_INVITATION_CODE` | Check code or request new code |
| 404 | `INVITATION_NOT_FOUND` | Refresh received list |
| 404 | `MEMBER_NOT_FOUND` | Refresh member list |
| 409 | `ALREADY_IN_HOUSEHOLD` | Cannot create, join, respond to invitation or activate personal directly |
| 409 | `INVITEE_ALREADY_IN_HOUSEHOLD` | Recipient is ineligible |
| 409 | `INVITATION_ALREADY_EXISTS` | Pending invitation already exists |
| 409 | `INVITATION_NOT_PENDING` | Refresh invitation list |
| 409 | `ADMIN_CANNOT_LEAVE` | Transfer admin first or explicitly delete household |
| 409 | `CANNOT_REMOVE_ADMIN`, `INVALID_ADMIN_TARGET` | Refresh member list and permissions |
| 409 | `PENDING_RESTOCKS` | Complete purchased-item restocking first |
| 429 | `RATE_LIMIT_EXCEEDED` | Respect retry timing supplied by the existing rate limiter |
| 500 | Server error | Show a generic failure, avoid exposing internal details |

Code-joining limits: 20 attempts per authenticated user per 15 minutes and 60 per IP per 15 minutes. Sending invites: 20 requests per authenticated user per hour. Existing auth rate limits also remain active. Unexpected errors use the existing error middleware; do not assume this table is exhaustive.

## 13. Integration and verification status

- Single-account Postman collection: 44/44 requests passed, reported by the backend developer. It exercises all 18 endpoints, with negative-only checks for actions that require another user. Authentication login requests are included for setup and persistence checks.
- Verified in that suite: Personal Use, creation/ADMIN assignment, details, member listing, rename, code retrieval/regeneration, self-invite rejection, invalid joining and invitation responses, admin departure/self-removal/self-transfer restrictions, confirmed deletion of a temporary one-member household, personal workspace restoration and persistent onboarding.
- Still to verify: successful username invitations, competing pending invitations and cancellation, successful invitation acceptance/decline and code joining, MEMBER permissions, successful member leave/removal/transfer, multi-member deletion, unverified recipient rejection, populated household deletion and shopping claim/restock rules, direct workspace authorization checks and concurrent requests. Initial incomplete-onboarding coverage depends on the test account's starting state.
- Reference files: `MISE_Single_Account.postman_collection.json`, `MISE_Single_Account.postman_environment.json`, `MISE_Household_Workspace.postman_collection.json`, `MISE_Household_Workspace.postman_environment.json`, `MISE_Household_Test_Guide.md`, `MISE_workspace_access_check.mjs` and existing `MISE_Authentication_API.md`.
- Documentation reflects the implementation supplied in Steps 25–33 and test definitions; the latest local backend source was not independently inspected for this document. No claim of production readiness is made.
