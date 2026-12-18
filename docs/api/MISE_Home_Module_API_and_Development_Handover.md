# MISE Home — API reference and development decisions

**Step 51.11 · Home & Alerts (UI-08) and Household Management (UI-08A)**

Home reads the signed-in user’s active workspace, shows Pantry and Monthly Shopping information, and lets the user manage their account and SMS alerts. The backend adds five account operations and five notification operations. Existing services remain responsible for workspace membership, inventory and shopping.

## 1. Endpoint directory

All paths include `/api`. Use the configured backend host, which defaults to `http://localhost:5000` for local development. All ten settings operations require a verified account and a valid bearer session. They return HTTP 200 on success.

| Method and path | Purpose | Effect on success |
|---|---|---|
| `PATCH /api/auth/profile` | Change first name, last name or both | Return the updated user and keep the session |
| `PATCH /api/auth/username` | Change the unique username | Return the updated user and keep the session |
| `PATCH /api/auth/password` | Verify and replace the password | Revoke every session and require login |
| `POST /api/auth/email/request-otp` | Send a verification code to the new email | Keep the current verified email and session active |
| `POST /api/auth/email/verify-otp` | Confirm the new address in the originating session | Update and verify the address, then revoke every session |
| `GET /api/notifications/preferences` | Read the caller’s phone and consent state | Return current preferences |
| `POST /api/notifications/phone/request-otp` | Start phone verification | Return the masked destination and timers |
| `POST /api/notifications/phone/verify-otp` | Confirm ownership of the number | Save the verified number with SMS switched off |
| `PATCH /api/notifications/preferences` | Enable or disable SMS | Record or withdraw consent while retaining the verified phone |
| `DELETE /api/notifications/phone` | Remove the phone | Cancel pending verification and clear the phone and consent |

Sections 2–3 cover the shared HTTP contract and existing APIs. Sections 4–5 give request bodies and response fields for the ten settings operations. Section 6 covers Household actions. Sections 7–11 describe errors, business rules and backend responsibilities.

## 2. HTTP contract

Use the access token for protected calls. Send JSON for requests with bodies. Add `X-Workspace-Id` to Pantry and Shopping requests. The ten settings operations use the authenticated user and session. The client cannot choose a target user, pass a consent timestamp or supply a challenge identifier.

```http
GET /api/pantry/items?filter=ALL HTTP/1.1
Authorization: Bearer <access-token>
X-Workspace-Id: 42
Accept: application/json
```

### Authentication and sessions

| Existing endpoint | Request body | Result |
|---|---|---|
| `POST /api/auth/login` | `{"identifier":"mira_reed","password":"<current-password>"}` | Use a username or email. Returns `data.user`, `data.workspace` and `data.session`. |
| `POST /api/auth/refresh` | `{"refreshToken":"<refresh-token>"}` | Rotates the refresh token. Persist both new tokens together. |
| `POST /api/auth/logout` | None. Supply the bearer token. | Revokes only the current session. Returns `data.loggedOut: true`. |

Read `data.session.accessToken`, `refreshToken`, `expiresInSeconds` and `refreshTokenExpiresAt` from the returned session. Serialize concurrent refresh attempts so two requests cannot reuse the same refresh token. When `loginRequired` is true, discard both credentials and cancel queued refreshes.

### Response envelopes

All ten operations return HTTP **200** on success with `success`, `message` and `data`. The tables and samples below give the contents of `data` unless they show a complete envelope. Branch on HTTP status and `error.code`. Message wording can change.

```json
{
  "success": false,
  "message": "Request validation failed",
  "error": {
    "code": "VALIDATION_ERROR",
    "details": [
      {"field": "body.firstName", "message": "Name is required"}
    ]
  }
}
```

The settings request schemas are strict. Omit unused fields. A code is a six-digit string so that leading zeroes survive. Personal details, identifiers and codes in the examples are fictional.

## 3. Home & Alerts

### Load the active workspace

1. After sign-in, load `GET /api/auth/me` and `GET /api/workspaces/context`. If onboarding is incomplete, follow `nextScreen: "ONBOARDING"` and wait for a workspace.
2. Use `data.workspace.id` and `data.workspace.timezone` from the context response. Login and `/me` expose the workspace ID as `data.workspace.workspaceId`. Keep IDs as strings.
3. With the current workspace ID, fetch the Pantry overview and next calendar month’s plan in parallel. Load preferences when displaying the SMS setting. Render independent loading, empty and retry states. A failed request must never appear as zero stock.
4. Discard responses belonging to a previous workspace. After a Household change, refresh context and reload workspace data. On `409 WORKSPACE_CONTEXT_CHANGED`, stop pending writes and ask the user to review them in the current workspace.
5. Refresh the affected card after a Pantry or Shopping change. Replace the displayed profile from the update response. Reset account and workspace state on logout.

| Home element | Existing request | What the client reads |
|---|---|---|
| Account header | `GET /api/auth/me` | `data.user` and account workspace summary |
| Workspace | `GET /api/workspaces/context` | `data.onboardingCompleted`, `data.nextScreen` and `data.workspace` |
| Pantry cards | `GET /api/pantry/items?filter=ALL` | `data.summary.all`, `lowStock`, `expiring`. One response supplies all three counts. |
| Low stock | `GET /api/pantry/items?filter=LOW_STOCK` | Filtered items and `filteredCount` |
| Expiry | `GET /api/pantry/items?filter=EXPIRING` | Includes `EXPIRING_SOON`, `EXPIRES_TODAY` and `EXPIRED` |
| Next month | `GET /api/shopping/monthly?year=2027&month=1` | Example for December 2026. Use workspace time, including December rollover. |
| Household | `GET /api/households/current` and `GET /api/households/current/members` | Current Household and its members when mode is `HOUSEHOLD` |

### Map the response to the screen

**Greeting and workspace label.** Use `data.user.firstName` for the greeting. Use the context’s `workspace.mode` and `workspace.household.name` for the overview. A user has a Personal workspace and can belong to one Household at a time. Household membership makes that shared workspace active. The server validates the expected workspace on each Pantry and Shopping request. Changing the header cannot switch workspaces.

For an onboarded Household member, the context response contains a `data` object like this.

```json
{
  "onboardingCompleted": true,
  "nextScreen": "MAIN_APP",
  "workspace": {
    "id": "42",
    "mode": "HOUSEHOLD",
    "timezone": "Europe/Rome",
    "household": {"id": "8", "name": "Maple House", "role": "MEMBER"}
  }
}
```

For Personal mode, `workspace.mode` is `PERSONAL` and `workspace.household` is null. Before onboarding, `workspace` is null. The existing `POST /api/workspaces/onboarding/personal` operation accepts a body such as `{"timezone":"Europe/Rome"}`. The timezone defaults to UTC when omitted.

**Pantry overview.** Count items with positive total quantity. Each product counts once, even if it has several batches. The summary describes all active items. Search and filters change `items` and `filteredCount`. An item can be both low and expiring, so the two counts can overlap.

**Needs attention.** Read `name`, `lowStock`, `nextExpiryDate`, `expiryStatus` and `daysUntilExpiry` from Pantry items. Use the earliest dated batch for the item’s expiry display. Distinguish an already expired item from one expiring soon. “View pantry” opens the corresponding filter. The overview remains available when the user has SMS switched off.

**Next month’s plan.** Always pass both `year` and `month`. Omitting both selects the current month. Show the planned count from `data.summary.totalItems`. In Household mode, “still need a buyer” corresponds to `toBuyCount`, because claimed items already have a buyer. In Personal mode, show remaining purchases without assignment language. Open the plan for the same year and month. Use `data.plan.exists` and `data.plan.canAddItem` for the empty state and available actions.

Read `data.plan.year`, `data.plan.month`, `data.sections.essential` and `data.sections.optional`. The two independent breakdowns in `data.summary` count the same items.

- `totalItems = essentialCount + optionalCount`
- `totalItems = toBuyCount + claimedCount + purchasedCount`
- `purchasedCount = purchasedAwaitingPantryCount + restockedCount`

`rolledOverCount` is an additional attribute of the items already counted. Never add it to the total.

## 4. Account Settings

| Request | JSON body | Successful result in `data` |
|---|---|---|
| `PATCH /api/auth/profile` | `{"firstName":"Mira","lastName":"Reed"}` | `user` with updated names |
| `PATCH /api/auth/username` | `{"username":"mira_reed"}` | `user` with updated username |
| `PATCH /api/auth/password` | `{"currentPassword":"<current-password>","newPassword":"<new-password>","confirmNewPassword":"<new-password>"}` | `{"passwordChanged":true,"loginRequired":true}` |
| `POST /api/auth/email/request-otp` | `{"newEmail":"mira.new@example.com","currentPassword":"<current-password>"}` | Normalized target, verification flag and timers |
| `POST /api/auth/email/verify-otp` | `{"newEmail":"mira.new@example.com","currentPassword":"<current-password>","code":"012345"}` | Updated `user`, `emailChanged: true`, `loginRequired: true` |

### Names and username

Submit either name or both. Each supplied name is trimmed and must contain 1–80 characters. Omitted fields keep their values. A username is trimmed, unique and 3–30 characters long, matching `^[a-zA-Z0-9_]+$`. Repeating an unchanged valid value succeeds. These edits preserve the session. A complete profile response looks like this.

```json
{
  "success": true,
  "message": "Profile updated successfully",
  "data": {
    "user": {
      "id": "17",
      "username": "mira_reed",
      "firstName": "Mira",
      "lastName": "Reed",
      "email": "mira@example.com",
      "emailVerified": true,
      "createdAt": "2026-10-19T12:00:00.000Z",
      "lastLoginAt": "2026-12-18T08:30:00.000Z"
    }
  }
}
```

### Password

Verify the current password. The new password must differ, contain at least 12 Unicode code points and match its confirmation. All password inputs have a 72-byte UTF-8 limit. Keep whitespace intact. On success the server revokes all sessions, including the caller’s. Route directly to login and clear any sensitive form state.

### Email

Trim and lowercase a valid address of at most 254 characters. The target must differ from the current address and be available. The first step sends a code to the new address. The original verified email remains active while verification is pending.

```json
{
  "email": "mira.new@example.com",
  "verificationRequired": true,
  "expiresInSeconds": 600,
  "resendAfterSeconds": 60
}
```

Verify the code in the same session with the same target address and current password. A password change invalidates the challenge. The server rechecks the password and email availability before applying the change.

On success, the password stays the same and all sessions are revoked. Show the new email on the sign-in screen. The verification response includes the updated address and `emailVerified: true` in `data.user`.

### Session effects

| Action | Current session | Other sessions |
|---|---|---|
| Change name or username | Active | Active |
| Request an email code | Active | Active |
| Change password or complete email verification | Revoked | Revoked |
| Verify or remove a phone, or change SMS consent | Active | Active |
| Log out | Revoked | Active |

## 5. Phone verification and SMS consent

| Request | JSON body | Successful result in `data` |
|---|---|---|
| `GET /api/notifications/preferences` | None | Current preferences |
| `POST /api/notifications/phone/request-otp` | `{"phoneNumber":"+12025550123"}` | Masked number and timers |
| `POST /api/notifications/phone/verify-otp` | `{"phoneNumber":"+12025550123","code":"012345"}` | Verified preferences with SMS off |
| `PATCH /api/notifications/preferences` | `{"smsEnabled":true}` or `{"smsEnabled":false}` | Updated preferences |
| `DELETE /api/notifications/phone` | None | Cleared preferences |

**One switch controls all four notification types.** Low stock, expiring soon, daily consumption and monthly shopping share the account’s SMS consent. There are no per-category or per-Household switches. Phone verification codes can be sent while alerts are off so that a user can set up their number.

Use an international phone number matching `^\+[1-9]\d{1,14}$` after trimming. Send the original full number for verification. The masked value is for display only. The request response contains no OTP or challenge ID.

```json
{
  "maskedPhoneNumber": "+*******0123",
  "expiresInSeconds": 593,
  "resendAfterSeconds": 54
}
```

The example below shows the complete preferences response after explicit opt-in.

```json
{
  "success": true,
  "message": "Notification preferences retrieved successfully",
  "data": {
    "phoneNumber": "+12025550123",
    "phoneVerified": true,
    "phoneVerifiedAt": "2026-12-18T08:35:12.000Z",
    "smsEnabled": true,
    "smsConsentAt": "2026-12-18T08:35:20.000Z"
  }
}
```

| User action | State and Flutter behavior |
|---|---|
| Request a new number | Verification and consent are cleared when the new challenge is issued. Reload preferences after interrupted delivery. A previously stored number alone cannot establish verification. |
| Enter the OTP | Use the same user, session and full phone number. Only the current challenge can succeed. Reject reuse or a cancelled challenge. |
| Complete verification | Show a verified phone and a separate, initially off SMS switch. |
| Enable SMS | Require a verified number and explicit consent. A repeated enable preserves the consent timestamp. |
| Disable SMS | Keep the verified phone, clear consent and its version. Re-enabling creates a fresh consent context. |
| Remove phone | Cancel outstanding verification and clear the phone, verification and consent. The two flags return false and all three nullable values return null. |

The server binds the OTP to the account, session, normalized number and current challenge. Verification consumes the code. Removing a pending challenge prevents its reuse. Requesting the same already verified number returns `409 PHONE_ALREADY_VERIFIED`.

These settings apply to the individual account. A Household administrator cannot opt in other members. The account owner’s preferences response can include their full number. Keep it out of analytics, debug logs and shared screenshots.

## 6. Household Management

Use the existing Household endpoints with the bearer token. The server resolves membership. Creating a Household or sending an invitation returns HTTP 201. The other operations below return HTTP 200 on success.

| Endpoint | Who can use it | Body or screen behavior |
|---|---|---|
| `POST /api/households` | User outside a Household | `{"name":"Maple House","timezone":"Europe/Rome"}`. The creator becomes admin. Omitting timezone uses the Personal timezone. |
| `POST /api/households/join` | User outside a Household | `{"invitationCode":"Abcd1234Efgh5678"}`. Accepts an optional timezone. Returns the active Household context. |
| `GET /api/households/current` | Member or admin | Show `name`, `memberCount`, `role`, `timezone` and `workspaceId`. |
| `GET /api/households/current/members` | Member or admin | Use `members[].isCurrentUser` to label “You”. Use `userId` for member actions. The membership has its own `id`. |
| `GET /api/households/current/invitation-code` | Member or admin | Retrieve the Household’s current code. |
| `POST /api/households/current/invitation-code/regenerate` | Admin | Replace the current code. Use the new value for future joins. |
| `POST /api/households/current/invitations` | Member or admin | `{"username":"mira_reed"}`. Invite a verified user outside a Household. |
| `GET /api/households/current/invitations` | Member or admin | List pending sent invitations, including inviter and invitee. |
| `GET /api/households/invitations/received` | User outside a Household | List pending invitations addressed to the caller. |
| `POST /api/households/invitations/{invitationId}/accept` | Invitee | Send `{}` or an optional timezone. Returns the joined workspace context. |
| `POST /api/households/invitations/{invitationId}/decline` | Invitee | Decline a pending invitation without changing workspace. |
| `PATCH /api/households/current` | Admin | `{"name":"Maple House"}`. Trim the name and require 1–100 characters. |
| `POST /api/households/current/transfer-admin` | Admin | `{"userId":"17"}`. Promote an existing member and return the previous admin to member status. |
| `POST /api/households/current/leave` | Non-admin member | Return to Personal mode. An admin must first transfer administration or delete the Household. |
| `DELETE /api/households/current/members/{userId}` | Admin | Remove a member. The admin cannot be removed through this operation. |
| `DELETE /api/households/current` | Admin | `{"confirm":true}`. Delete the Household and its shared workspace data. |

**Invitations.** A code contains 16 letters, digits, underscores or hyphens. Self-invitations and duplicate pending invitations are rejected. Creating or joining a Household cancels other pending invitations for that user. A Household member cannot receive an invitation to join another Household.

**Departure.** A member with purchases awaiting restock must restock them before leaving or being removed. Departure releases their claims, reconciles automatic low-stock tasks and cancels pending invitations they sent. Refresh the affected user’s workspace context and discard stale Household data. Account-level consent remains separate from membership. A former member is ineligible for subsequent delivery from that Household.

## 7. Error handling and limits

| HTTP | Representative `error.code` values | Client action |
|---|---|---|
| 400 | `VALIDATION_ERROR`, `INVALID_JSON` | Map `error.details[].field` to inputs when present. Check JSON shape and types. |
| 400 | `PASSWORD_UNCHANGED`, `EMAIL_UNCHANGED` | Ask for a different value. |
| 400 | `INVALID_OTP`, `INVALID_PHONE_OTP` | Keep verification open. Check the code, destination and original session. |
| 400 | `OTP_EXPIRED`, `PHONE_OTP_EXPIRED` | Discard the old code. Request a fresh one after cooldown. |
| 400 | `WORKSPACE_ID_REQUIRED`, `INVALID_WORKSPACE_ID` | Reload context and use its ID in the workspace header. |
| 401 | `TOKEN_EXPIRED` | Refresh once if the session is eligible, then retry the read with the new token. |
| 401 | `AUTHENTICATION_REQUIRED`, `INVALID_SESSION`, `INVALID_REFRESH_TOKEN` | Check authentication. Clear revoked credentials and return to login. |
| 403 | `INVALID_CURRENT_PASSWORD` | Ask for the current password again. Preserve the active session. |
| 403 | `EMAIL_NOT_VERIFIED`, `ONBOARDING_REQUIRED` | Continue the corresponding account flow. |
| 403 | `ADMIN_PERMISSION_REQUIRED`, `HOUSEHOLD_MEMBERSHIP_REQUIRED` | Reload the caller’s role and available actions. |
| 404 | `INVALID_INVITATION_CODE`, `INVITATION_NOT_FOUND` | Ask for the latest code or refresh received invitations. |
| 404 | `USER_PREFERENCES_NOT_FOUND` | Treat missing preferences as an account setup issue. Avoid showing a successful opt-out. |
| 409 | `USERNAME_ALREADY_EXISTS`, `EMAIL_ALREADY_EXISTS` | Ask for an available value. The server rechecks uniqueness on write. |
| 409 | `PHONE_ALREADY_VERIFIED`, `PHONE_VERIFICATION_REQUIRED` | Refresh preferences and show the applicable verification or opt-in action. |
| 409 | `WORKSPACE_CONTEXT_CHANGED` | Clear the stale workspace view and reload context. |
| 409 | `ADMIN_CANNOT_LEAVE`, `PENDING_RESTOCKS` | Transfer administration or complete outstanding restocks as applicable. |
| 409 | `INSUFFICIENT_STOCK`, `ITEM_DELETION_REQUIRED`, `PANTRY_QUANTITY_CHANGED` | Review the current quantity and obtain confirmation before full removal. |
| 429 | `RATE_LIMIT_EXCEEDED`, `SMS_GATEWAY_RATE_LIMIT` | Respect `Retry-After` or `error.details.retryAfterSeconds` when supplied. |
| 429 | `OTP_COOLDOWN`, `OTP_REQUEST_LIMIT`, `OTP_ATTEMPTS_EXCEEDED`, `PHONE_OTP_COOLDOWN`, `PHONE_OTP_REQUEST_LIMIT`, `PHONE_OTP_ATTEMPTS_EXCEEDED` | Disable rapid retries. After attempts are exhausted, start a new challenge when allowed. |
| 503 | `EMAIL_DELIVERY_FAILED`, `OTP_SERVICE_UNAVAILABLE`, `PHONE_VERIFICATION_UNAVAILABLE`, `PHONE_OTP_DELIVERY_FAILED`, `PHONE_OTP_SERVICE_UNAVAILABLE`, `SMS_GATEWAY_UNAVAILABLE` | Show temporary unavailability and retain a manual retry path. A timeout can follow an accepted submission. |
| Other | Provider errors or `INTERNAL_SERVER_ERROR` | Display a safe fallback. Record the operation, time, status and code without the request body. |

### Timing and limits

Use the returned OTP timers. Configured values can vary and time spent submitting an SMS reduces the remaining window.

| Protection | Default limits |
|---|---|
| OTP lifetime, resend delay, attempts and requests | 600 seconds, 60 seconds, 5 attempts, 5 requests per hour. Phone requests track the account and destination. |
| Profile and username | Shared 30 requests per user per 15 minutes |
| Password and both email operations | Shared 10 per user and 30 per IP per 15 minutes |
| Phone OTP request | 20 per IP per 15 minutes and 30 per hour through the shared request limiter |
| Phone OTP verification | 30 per IP and 20 per user per 15 minutes |
| SMSGate submissions | Rolling 5 per minute and 30 per hour. Ordinary notifications leave 1 per minute and 5 per hour for OTP traffic. |

The submission limits apply across the gateway. A long message may use several slots. The OTP reserve reduces the capacity available to notifications. It does not increase total throughput.

## 8. Inventory, alerts and scheduled summaries

### Consumption history

| Operation | Inventory result | Consumption entry |
|---|---|---|
| `POST /api/pantry/items/{itemId}/consume` with `{"quantity":3}` | Reduce available quantity | `PARTIAL` |
| `DELETE /api/pantry/items/{itemId}` with `{"confirm":true,"reason":"CONSUMED","expectedTotalQuantity":7}` | Confirm consumption of the entire remaining amount | `COMPLETE` |
| Same deletion with `reason: "REMOVED"` | Discard or remove item | None |
| Correct a batch, remove a batch or reject an invalid request | Apply a correction or reject the operation | None |

Use the current total for full consumption. If another member changed the stock, refresh and obtain fresh confirmation. The history snapshot retains the workspace, actor, item name, product key, quantity, unit and consumption time when the deleted item reference becomes null. Consumption cleanup runs daily and removes records older than 90 days in batches of 1,000.

### How consumption affects Shopping

Partial consumption uses the earliest expiry date first. Undated batches follow dated batches. Ties use creation time, then batch ID. A successful response includes `consumedQuantity`, `removedBatchIds`, `updatedBatchIds` and the refreshed `item`.

- If the requested amount exceeds the total, reject it with `INSUFFICIENT_STOCK`. If it equals the total, return `ITEM_DELETION_REQUIRED` and let the user confirm the reason.
- `CONSUMED` records the remaining amount and evaluates automatic replenishment at zero stock. `REMOVED` clears the related unclaimed automatic Shopping task without increasing consumption. Both paths resolve the deleted item’s active alerts.
- A positive minimum can create a low-stock Shopping suggestion. The target is the minimum plus one default quantity step, capped at the supported maximum. Subtract the current quantity to obtain the suggestion. The automatic task can be updated or removed while unclaimed. Preserve a buyer’s existing claim.

### Alerts

- **Low stock** applies to an item with positive stock at or below a positive minimum. Setting the minimum to zero disables this warning. The same active condition produces one alert episode. Recovery and a later threshold crossing can start a new episode.
- **Expiring soon** applies to each dated batch with positive quantity from three days before expiry through the expiry date, using the workspace calendar. Wording depends on the remaining days. Updating the wording of an active warning keeps the same episode. Only a new episode queues an alert SMS.
- **Expired** remains visible in the Pantry expiry view. The SMS alert event types are `LOW_STOCK` and `EXPIRING_SOON`.
- **Before submission**, the backend rechecks the recipient, current alert, item or batch and event lifetime. A condition resolved while waiting can be skipped.

Alerts use a short description and a final line directing the user into MISE. Household messages include the Household name. These examples show intended wording.

```text
MISE - Alert
Eggs are low in stock.
Open MISE to view more.
```

```text
MISE - Alert
Household: Maple House
Milk is expiring tomorrow.
Open MISE to view more.
```

| Days until expiry in the workspace | Alert sentence |
|---|---|
| 0 | Milk is expiring today. |
| 1 | Milk is expiring tomorrow. |
| 2 | Milk is expiring the day after tomorrow. |
| 3 | Milk is expiring in 3 days. |

Preserve the footer on a separate line. When preparing a queued alert, calculate the relative date again so a message crossing midnight uses the current wording.

### Scheduled summaries

| Event | When it becomes due | Content |
|---|---|---|
| `DAILY_CONSUMPTION` | Workspace midnight | Previous local calendar day. Sum quantities by product key and unit within the workspace, using the latest recorded display name. |
| `MONTHLY_SHOPPING` | Workspace midnight on day 1 | Plan for the month that just began. Group outstanding items by essential and optional and count purchases. |

The dashboard previews next month. The monthly SMS covers the month starting at that boundary. Calculate local midnight boundaries separately across daylight-saving changes. The daily range includes the start and excludes the next midnight.

The scanner can catch up during the first six elapsed hours after the boundary. Exactly six hours is outside the window. The workspace must predate the boundary. Phone verification, consent and, for Household users, membership must already be in place before it. Empty periods can be recorded with zero deliveries. Reprocessing an existing period does not create duplicates. Initial delivery expires 24 hours after the boundary for summaries and 24 hours after creation for alerts.

**Daily grouping.** Household totals combine consumption by all members within that workspace. Quantities with different units stay separate. Each product and unit combination counts once, using its most recent recorded name.

**Monthly grouping.** Outstanding items include `TO_BUY` and `CLAIMED`. Purchased items include `PURCHASED_AWAITING_PANTRY` and `RESTOCKED`. The summary lists outstanding items under `ESSENTIAL` and `OPTIONAL` and counts purchased items separately. Closed plans use the status captured at closure. A missing or empty plan produces no SMS.

## 9. Recipient selection and SMS delivery

1. **Resolve the workspace.** For Personal mode, consider its owner. For Household mode, consider current members individually, including the administrator.
2. **Check eligibility.** Require verified email, a valid verified phone number, enabled SMS and recorded consent with a version. Snapshot the recipient context using workspace, user, membership, phone verification and consent. Leaving and rejoining or withdrawing and renewing consent changes that context.
3. **Record the event.** Deduplicate within the workspace by event type and identity. An alert uses its episode identity. A summary uses the reporting period. Each eligible recipient gets independent tracking for each part.
4. **Split when necessary.** A short SMS remains one message. Long messages use a 400 UTF-16 code unit application limit per part including a header such as `MISE #42 (1/2)`. Keep Unicode characters intact. Removing the headers and joining the ordered bodies must reproduce the original. Carrier segment counts can differ from application parts.
5. **Validate and submit.** Claim each due row, recheck current conditions and eligibility, and persist the provider message ID before the external request. SMSGate receives an encrypted phone number and message. Submission and final delivery are separate events.
6. **Reconcile.** Use the recorded provider ID to check uncertain outcomes. A phone may receive a message before MySQL reflects the final status. Repeated submission after an ambiguous timeout risks duplicate SMS.

| History status | Meaning |
|---|---|
| `PENDING` | Waiting for submission or a safe retry before submission |
| `SENDING` | Submission has begun |
| `QUEUED` | Gateway processing is in progress |
| `SENT` | Sending reported, final delivery unconfirmed |
| `DELIVERED` | Delivery confirmed for this recipient and part |
| `FAILED` | Confirmed failure or invalid message |
| `SKIPPED` | Ineligible, stale, expired or cancelled |
| `UNKNOWN` | Outcome uncertain. Check the provider ID and next scheduled reconciliation. |

### Duplicate prevention and cancellation

An event can have several recipients and several parts. Count a recipient’s message as delivered only after every part for that recipient reaches `DELIVERED`. The delivery worker claims due rows using a processing token and a two-minute lease. A recorded provider ID directs subsequent processing to status reconciliation. An uncertain outcome must never trigger a blind resend.

A changed consent version, replaced number or different membership invalidates the original recipient context. If the gateway still reports the message as pending, the service attempts cancellation. A cancellation can race with transmission, so a message already handed to the carrier may still arrive. The worker reconciles the provider’s outcome against the existing history row.

The normal pending-status check is due after one minute. Sent and uncertain outcomes generally use five-minute follow-ups. The monitoring window extends 24 hours beyond event expiry. Once it ends, an unconfirmed outcome can remain `SENT` or `UNKNOWN` without another scheduled check.

## 10. Backend and database responsibilities

| Responsibility | Main implementation paths relative to the backend |
|---|---|
| Route registration and lifecycle | `src/app.js`, `src/server.js`, `src/jobs/notification.job.js`, `src/jobs/pantryConsumptionCleanup.job.js`, `src/jobs/monthlyPlan.job.js` |
| Account | `src/routes/auth.routes.js`, `src/validators/auth.validation.js`, `src/controllers/auth.controller.js`, `src/services/account.service.js`, `src/services/otp.service.js` |
| Phone and consent | `src/routes/notification.routes.js`, `src/validators/notification.validation.js`, `src/controllers/notification.controller.js`, `src/services/notificationPreference.service.js`, `src/services/phoneOtp.service.js` |
| Pantry inputs | `src/services/pantryConsumption.service.js`, `src/services/pantryAlert.service.js` |
| Scheduling and delivery | Under `src/services/`, see `notificationEvent.service.js`, `notificationRecipient.service.js`, `notificationSummary.service.js` and `notificationDelivery.service.js` |
| SMSGate and message text | `src/services/smsProvider.service.js`, `src/services/smsRateLimit.service.js`, `src/utils/smsMessage.utils.js`, `src/utils/smsMultipart.utils.js` |

| Store | Responsibility |
|---|---|
| `users`, `sessions` | Identity, verified email and active credentials. Account writes lock and recheck user and session in a transaction. |
| `user_preferences` | Per-user phone, verification time, SMS flag, consent time and version. The active phone challenge is bound to the account on the server. |
| `workspaces`, `household_members` | Scope, local calendar and current membership |
| `pantry_consumption_history` | Immutable consumption snapshots used for aggregation during the retention period |
| `alerts` | Active and resolved conditions linking items and batches |
| `notification_events` | Workspace, event type, deduplication key, message, alert or reporting date and expiry |
| `notification_history` | Event, recipient context, channel, part number and count, processing token, attempts, provider ID, status and timestamps |
| Redis | OTP digests, expiry, attempt counters, cooldowns and rate limits |

The existing Node process hosts the monthly plan, consumption cleanup and notification jobs. Startup connects MySQL and Redis and starts listening before launching jobs. Shutdown requests all three jobs to stop, closes HTTP, waits for job outcomes and disconnects both stores. The notification job runs a workspace scan and a delivery loop in the same process. Existing delivery records carry reconciliation and cancellation state. This keeps deployment within the existing Node.js, MySQL and Redis architecture.

### API boundaries

- Home reuses Pantry counts, Monthly Shopping and Household membership. There is no separate dashboard resource to synchronize.
- The backend owns recipient selection, scheduling, deduplication and SMSGate credentials. Flutter manages the user’s preferences and displays workspace data.
- The four event types share a single SMS channel and a single consent decision. The public Home API exposes no manual resend, summary trigger, delivery-history or consumption-aggregation endpoints.
- The 90-day cleanup applies to consumption records. It does not define a retention policy for notification history.

## 11. SMSGate configuration

The backend uses SMSGate with an online Android device and an SMS-capable SIM. Flutter communicates only with the MISE backend. Keep gateway credentials, passphrases, OTP values and full phone numbers out of application logs.

| Setting | Meaning or default |
|---|---|
| `SMS_PROVIDER` | `smsgate` for real verification and delivery. Live phone verification and scheduled delivery require this provider. The mock provider cannot verify a phone or run scheduled delivery. |
| `SMSGATE_USERNAME`, `SMSGATE_PASSWORD`, `SMSGATE_DEVICE_ID` | Server-side credentials and registered device. Keep the device online and able to send SMS. |
| `SMSGATE_ENCRYPTION_PASSPHRASE` | Matching 64-hex-character secret on the server and device |
| `SMSGATE_TIMEOUT_MS`, `SMSGATE_ENCRYPTION_ITERATIONS` | 15000 and 1400000 by default |
| `NOTIFICATION_JOB_ENABLED` | Defaults to `false`. Set to `true` with the live provider for scheduled processing. Restart after configuration changes. |
| `NOTIFICATION_SCAN_INTERVAL_MS`, `NOTIFICATION_DELIVERY_INTERVAL_MS` | 60000 and 15000 by default. These are loop intervals. A row’s next check may be later. |
| `NOTIFICATION_WORKSPACE_BATCH_SIZE`, `NOTIFICATION_DELIVERY_BATCH_SIZE` | 25 workspaces and 10 deliveries |
| `SMS_GATEWAY_MAX_PER_MINUTE`, `SMS_GATEWAY_MAX_PER_HOUR` | 5 and 30 |
| `SMS_GATEWAY_OTP_RESERVE_PER_MINUTE`, `SMS_GATEWAY_OTP_RESERVE_PER_HOUR` | 1 and 5 |
| `OTP_SECRET` | Server-only 64-hex-character secret, separate from the gateway passphrase |
| `OTP_TTL_SECONDS`, `OTP_RESEND_COOLDOWN_SECONDS`, `OTP_MAX_ATTEMPTS`, `OTP_MAX_REQUESTS_PER_HOUR` | 600, 60, 5 and 5 |
| `DB_LOGGING` | Keep `false` to avoid logging sensitive request data. |

Disabling the notification job stops scheduled scans and delivery processing. A direct phone OTP request can still send a real SMS. The background job needs both `NOTIFICATION_JOB_ENABLED=true` and `SMS_PROVIDER=smsgate`. Changing an environment setting takes effect after restart.
