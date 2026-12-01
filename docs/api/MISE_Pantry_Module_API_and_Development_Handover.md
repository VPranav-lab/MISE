# MISE --- Pantry Module API & Development Handover

**Project:** MISE --- Smart Pantry & Cooking\
**Module:** Pantry, stock batches, barcode lookup and item images\
**Deliverable:** D3 · Backend / Flutter integration\
**Document version:** 1.0\
**Date:** 2 December 2026\
**Status:** Pantry Postman integration tests completed successfully, as
reported by the developer. This document records the agreed product
decisions and the API routes used by the test collection.

------------------------------------------------------------------------

## 0. Purpose --- read this before implementing the Flutter module

This is the standalone handover for the MISE Pantry module. It is
intended to be supplied to a teammate's ChatGPT conversation as the
module's product and integration context.

The Pantry module is not just an inventory CRUD screen. It connects:

1.  The Pantry list and item details.
2.  Manual food entry and barcode-assisted food entry.
3.  Item identity and stock batches.
4.  Quantity adjustment and consumption.
5.  Minimum-stock thresholds.
6.  Automatic LOW_STOCK tasks in the Quick Shopping List.
7.  Optional item photographs from the camera or gallery.
8.  Cloudinary image storage and cleanup.
9.  Personal or household workspace isolation.

### Instructions to the teammate and their ChatGPT

-   Treat this document as the agreed Pantry product behaviour and
    integration contract.
-   Do not redesign the Pantry flow or silently change the decisions in
    Section 3.
-   Do not change, duplicate or replace the existing Authentication or
    Household APIs. Use their existing session and workspace contracts.
-   Do not invent new backend endpoints. Use the paths in Section 4.
-   Keep item IDs and workspace IDs as strings. Do not parse database
    IDs into JavaScript/JavaScript-like floating-point numbers.
-   Send decimal quantities and thresholds as strings in JSON to
    preserve precision.
-   Use the active workspace returned by `GET /api/workspaces/context`.
    Send its workspace ID in `X-Workspace-Id` on Pantry endpoints.
-   The backend is authoritative for stock totals, thresholds, low-stock
    status, FEFO consumption and Shopping List reconciliation. Do not
    calculate and persist a second source of truth in Flutter.
-   Keep code clean and free of explanatory comments unless comments are
    specifically requested.
-   Work incrementally: implement one concrete flow, test it, then move
    to the next.

### Scope boundary

This document covers the Pantry module and its direct integrations. It
does not redefine Authentication, Household, Recipes, Cooking, Shopping
List or Home APIs. Where Pantry writes an automatic shopping task, that
is an internal backend integration with the existing Quick Shopping
List; it is not a new Flutter-facing Shopping API.

------------------------------------------------------------------------

## 1. Application context and navigation

MISE is a shared pantry and cooking helper. Its core loop is:

**What we have at home → what we can cook → what we need to buy → who
buys it.**

The app is not a nutrition or calorie-tracking application.

### Main application tabs

The main bottom navigation contains exactly four tabs:

-   **Pantry**
-   **Recipes**
-   **List**
-   **Home**

The Pantry screen is one of the primary tabs. Add Food, item details,
barcode result and delete confirmation are secondary screens or
overlays, not additional bottom tabs. Secondary screens use back
navigation and return to the originating Pantry context.

### Onboarding gate

After authentication, the client must call the existing
`GET /api/workspaces/context` endpoint. If `nextScreen` is `ONBOARDING`,
the main tabs---including Pantry---must remain inaccessible. The user
must complete the existing Personal Use or Household onboarding path
first.

After onboarding, use `workspace.id` from the context response as the
active workspace ID. Do not confuse the workspace ID with the household
ID.

Pantry requests require an authenticated, onboarded user and a valid
active workspace. The backend checks workspace access; a client-supplied
workspace ID is not authorization proof.

### Personal and household behaviour

-   A personal user sees and edits the Pantry belonging to their
    personal workspace.
-   A household user sees and edits the shared Pantry belonging to the
    active household workspace.
-   Pantry data is workspace-scoped, not simply user-scoped.
-   Both household ADMIN and MEMBER roles use the shared Pantry
    according to the existing workspace permission model. Do not invent
    Pantry-only admin restrictions unless the backend explicitly returns
    one.
-   When the active workspace changes, clear the previous workspace's
    Pantry cache and reload the new workspace. Do not replay an old
    write against a different workspace.

------------------------------------------------------------------------

## 2. Pantry user flow

### 2.1 Pantry list screen

The Pantry tab displays the current workspace's food inventory.

The agreed UI concepts are:

-   Pantry heading.
-   Search control.
-   Filter control.
-   Filters: **All**, **Expiring soon**, **Low stock**.
-   Pantry item cards.
-   A fixed **Add to Pantry** action above the bottom navigation; the
    item list itself remains scrollable.
-   Exactly one bottom tab is active at a time.

A Pantry card should be able to display:

-   Product name.
-   Product image or image placeholder.
-   Total quantity and unit.
-   Low Stock or expiry status.
-   Minimum-stock threshold where useful.
-   Next/earliest expiry information.
-   Storage location or per-location quantities.
-   Quantity minus and plus controls.

The total quantity represents the sum of all positive batches for that
Pantry item. Expiry date and storage location are batch-level details,
so one product may have several batches with different dates and
locations.

### 2.2 Search and filters

The list supports:

-   Partial search by item name.
-   Canonical ingredient name and aliases where available.
-   Barcode search.
-   Filter values `ALL`, `EXPIRING`, and `LOW_STOCK`.
-   Optional storage-location filtering.
-   Combined search and filters.

Agreed filter meaning:

-   `ALL`: all matching Pantry items.
-   `EXPIRING`: items expired, expiring today, or expiring within the
    next three days.
-   `LOW_STOCK`: items whose total quantity is less than or equal to a
    positive minimum-stock threshold.

An item with a zero threshold is not considered low stock for automatic
replenishment.

The repository ordering inspected for the Pantry item list is name
ascending, then ID ascending. Do not invent a different default ordering
without an agreed change.

When filtering by storage location, the item remains the same product.
Do not accidentally treat a location-filtered batch quantity as the
product's total quantity. The aggregate product total remains the sum of
its batches.

### 2.3 Add Food screen

The user can add food in two ways:

1.  **Scan a barcode** as an optional shortcut for packaged products.
2.  **Add manually** for unpackaged food, unknown barcodes, or users who
    prefer manual entry.

Manual entry must always remain available. Barcode lookup must never be
the only way to add food.

The Add Food form collects the product and initial stock information.
The agreed fields used by the Pantry create flow are:

-   `name`
-   `quantity`
-   `unit`
-   `storageLocation`
-   `expiryDate`
-   `minimumStock` (optional)
-   `packageQuantity` (where package information is used)
-   `packageUnit` (where package information is used)
-   `barcode` (optional for barcode-identified products)

The initial quantity becomes the first stock batch. A product and its
first batch are created together through the Pantry create endpoint.

Expiry date is specific to the physical package/batch. It must not be
fabricated from barcode product metadata.

### 2.4 Barcode-assisted Add Food flow

1.  The user opens Add Food and chooses Scan Barcode.
2.  Flutter scans the barcode using the device camera.
3.  Flutter requests the backend barcode lookup endpoint.
4.  The backend looks up the product through Open Food Facts.
5.  If found, Flutter displays the returned product details and allows
    the user to use them.
6.  The Add Food form is prefilled with available product metadata.
7.  The user reviews and can edit the name and other product details.
8.  The user enters the actual quantity, storage location and expiry
    date for the physical food.
9.  The user saves the item.

Important rules:

-   Barcode lookup is a lookup only. It does not create a Pantry item.
-   The user must confirm the product before it is saved.
-   Barcode data cannot determine the expiry date of the individual
    package. The user must enter the expiry date manually.
-   Do not add OCR expiry reading as an existing feature; it was
    identified as a possible later enhancement, not part of this
    implemented flow.
-   If the barcode is unknown or the lookup service is unavailable, show
    a clear fallback and allow **Add manually**.
-   A barcode result may contain a product image URL. A user-captured or
    gallery-selected image takes precedence over an external product
    image.

### 2.5 Photo selection or camera capture

The Add Food flow must let the user either:

-   Capture a new photograph with the phone camera, or
-   Select an existing photograph from the device gallery.

The image is optional. It must not block Pantry item creation.

Agreed user experience:

-   The user can choose/capture an image while adding an item.
-   Show a preview before the item is saved.
-   Allow the user to replace or remove the selected image before
    saving.
-   If no image is selected, create the Pantry item normally.
-   The backend image upload is a separate operation after the Pantry
    item has been created, because the image endpoint requires `itemId`.
-   Flutter should retain the selected local image while the create
    request runs, then upload it against the returned item ID.
-   If the image upload fails after item creation, do not create the
    Pantry item again. Keep the created item and let the user retry the
    image upload.
-   The user-uploaded image overrides an external Open Food Facts image.
-   Removing a user-uploaded image clears the stored user image. Do not
    attempt to delete an external Open Food Facts image from its
    provider.

### 2.6 Quantity stepper and stock adjustment

The Pantry card includes minus and plus quantity controls.

Agreed stock behaviour:

-   A positive stock addition is represented as a stock batch, not as a
    second Pantry product.
-   A minus operation consumes stock from the existing batches.
-   Consumption uses FEFO: batches with the earliest expiry date are
    consumed first; batches without an expiry date are consumed last.
-   Fully consumed batches are removed.
-   The displayed product quantity is the aggregate across its batches.
-   The product's unit is immutable after creation.

**Quantity must never become zero through the ordinary stepper or a
normal quantity update.**

If the current total is 1 and the user presses minus, Flutter must not
silently decrement the item to zero. The backend rejects a consume
request that would consume the entire remaining quantity with
`409 ITEM_DELETION_REQUIRED`. Flutter then shows the item-deletion
confirmation.

-   If the user cancels, stock remains unchanged.
-   If the user confirms that the item was consumed, Flutter calls the
    item DELETE endpoint with reason `CONSUMED`.
-   If the user is intentionally removing an item that was not consumed,
    the DELETE request uses reason `REMOVED`.

Never automatically retry a stale delete confirmation. If the quantity
changed, refresh the item and ask the user to confirm again against the
current quantity.

### 2.7 Delete Pantry item confirmation

Deleting a Pantry item is a deliberate action, not an accidental side
effect of the minus control.

The confirmation dialog must identify the item and offer:

-   **Cancel** --- close the dialog and leave all stock unchanged.
-   **Delete** --- confirm the deletion.

The API requires: - `confirm: true` - `reason: "CONSUMED"` or
`"REMOVED"` - `expectedTotalQuantity` equal to the latest displayed
total

The two reasons have different Shopping List effects:

-   `CONSUMED`: the food was used up. Reconcile/create the replenishment
    task before deleting the Pantry item.
-   `REMOVED`: the user intentionally removed the product. Remove
    eligible unclaimed automatic low-stock tasks for that item.

If the backend reports `PANTRY_QUANTITY_CHANGED`, the item changed since
the user saw the dialog. Refresh and show the current quantity; do not
silently repeat the delete.

------------------------------------------------------------------------

## 3. Agreed product and backend decisions

This section is the decision log. These decisions must be preserved in
the Flutter implementation and in future ChatGPT-assisted work.

### PANTRY-DD-001 --- Pantry item identity and stock batches

A Pantry item represents a product identity and its product-level
settings. Stock batches represent the physical quantities the user
currently has.

Identity is workspace-scoped:

-   For a manually entered item without a barcode: identity is based on
    name plus unit.
-   For a barcode-identified item: identity is based on barcode plus
    unit.
-   Adding the same identity in the same workspace reuses the existing
    Pantry item and creates another stock batch.
-   A different unit is a separate Pantry item.
-   The unit is immutable after creation.

Do not create a duplicate Pantry product merely because the user bought
another package.

### PANTRY-DD-002 --- Batch-level expiry and storage

Each batch stores its own:

-   Quantity.
-   Storage location.
-   Expiry date.

Expiry and storage are not product-wide fields. A single Pantry item may
have batches in the fridge and cupboard with different expiry dates.

The product's `totalQuantity` is computed by summing its positive
batches. The minimum-stock threshold belongs to the whole Pantry item,
not to an individual batch.

### PANTRY-DD-003 --- Minimum stock threshold is optional on first add

The threshold is not mandatory.

On the first Add Food flow:

-   Flutter may show an optional minimum-stock field.
-   If the user enters a value, save that value.
-   If the user leaves it empty, the backend assigns a default based on
    the unit.
-   The user can edit the threshold later.
-   Adding another batch must not reset or replace the existing product
    threshold.

Agreed defaults when the user does not specify a threshold:

  Unit         Default minimum stock
  ---------- -----------------------
  `PIECES`                       `1`
  `KG`                       `0.250`
  `LITERS`                   `0.250`
  `PACKS`                        `1`

A threshold of `0` disables automatic low-stock task generation for that
item.

### PANTRY-DD-004 --- Low-stock comparison

An item is low stock when:

`totalQuantity <= minimumStock`

The threshold must be greater than zero for automatic low-stock handling
to be active.

Do not use `<` instead of `<=`. Equality is low stock.

### PANTRY-DD-005 --- Automatic Quick Shopping List task

When an item becomes low stock, the backend automatically creates or
reconciles a Quick Shopping List task.

The automatic task uses:

-   Source: `LOW_STOCK`.
-   Quick list: `activeList = QUICK`.
-   Outstanding task states include `TO_BUY`, `CLAIMED`, and
    `PURCHASED_AWAITING_PANTRY`.
-   `RESTOCKED` is a completed state.

Duplicate prevention is required. There must be no more than one
outstanding automatic task for the same workspace, unit and
`lowStockProductKey`.

The identity key is based on the product identity: -
`N:<normalized-name>` for a name-identified product. - `B:<barcode>` for
a barcode-identified product.

Reconciliation behaviour:

-   Changing the threshold re-evaluates the current stock and reconciles
    the automatic task.
-   Increasing the threshold above current stock can create the task.
-   Repeating a threshold update must not create a duplicate.
-   If stock rises above the threshold, or the threshold is set to zero,
    eligible unclaimed automatic tasks can be removed.
-   Claimed or purchased tasks must not be silently deleted or
    overwritten by Pantry reconciliation.
-   Deleting an item with reason `REMOVED` removes eligible unclaimed
    automatic tasks.
-   Deleting an item with reason `CONSUMED` creates or preserves the
    replenishment task before the Pantry item is deleted.

The Shopping List reconciliation is a backend service integration.
Flutter should refresh the Quick Shopping List through its existing
Shopping API; it should not try to create a second automatic task
itself.

### PANTRY-DD-006 --- Never allow a zero-quantity Pantry item

A Pantry item must not remain in the Pantry with total quantity zero.

-   Initial quantity must be positive.
-   Negative quantities are prohibited.
-   A batch update to zero is not an ordinary way to delete a batch.
-   When a decrement would consume all remaining stock, the backend
    returns `409 ITEM_DELETION_REQUIRED`.
-   Flutter displays the deletion confirmation.
-   Cancel makes no changes.
-   Confirm calls the explicit DELETE endpoint with the current expected
    quantity and the selected deletion reason.

### PANTRY-DD-007 --- FEFO consumption

Consumption uses First Expired, First Out (FEFO):

1.  Consume from the batch with the earliest expiry date first.
2.  Continue into the next earliest-expiring batch if needed.
3.  Batches without an expiry date are consumed after dated batches.
4.  Delete batches when their remaining quantity reaches zero.

Do not implement consumption by arbitrarily decrementing one
product-level quantity without reconciling its batches.

### PANTRY-DD-008 --- Barcode is a prefill, not a save

The barcode lookup endpoint queries Open Food Facts API v3.6. It is not
a Pantry create endpoint.

-   Barcode input is validated as an 8--14 digit string.
-   Preserve the barcode as a string.
-   Normalize the provider response for the Flutter Add Food form.
-   A lookup result never creates a Pantry item by itself.
-   The user confirms and can edit the returned product information.
-   The expiry date is always entered by the user.
-   Manual entry remains available for unknown products and service
    failures.

Backend caching recorded for the lookup: - Successful result cache: 24
hours. - Not-found result cache: 5 minutes. - External provider failures
are returned as service errors, not cached as successful product
results.

### PANTRY-DD-009 --- User images are optional and stored in Cloudinary

Cloudinary is the storage provider for user-uploaded Pantry images.

The database stores: - `imageUrl` - `imagePublicId`

Image upload is a separate request after item creation. The upload uses
`multipart/form-data` with the field name `image`.

Image processing in the supplied service: - Validate and process the
uploaded file with Sharp. - Apply EXIF orientation. - Resize within 1600
× 1600 pixels without enlarging. - Convert to WebP at quality 82. -
Upload to Cloudinary folder `mise/pantry`.

Accepted upload types and size limits in the Postman tests: - JPEG -
PNG - WebP - Maximum file size: 5 MB

Image replacement: 1. Upload the new image. 2. Save its new URL and
public ID in MySQL. 3. After the database update succeeds, remove the
previous Cloudinary image. 4. If saving the new image metadata fails,
clean up the newly uploaded Cloudinary object.

Image removal clears `imageUrl` and `imagePublicId` and then removes the
corresponding Cloudinary object.

Pantry item deletion must clean up the user-uploaded Cloudinary image
after the database transaction has successfully committed. Cloudinary
cleanup must not run before a transaction that may still roll back.
Never delete an external Open Food Facts image.

### PANTRY-DD-010 --- Workspace isolation and transaction safety

Every Pantry read and write is scoped to the active workspace.

The Pantry router applies: - Authentication middleware. -
Onboarding-completion middleware. - Workspace middleware.

The workspace header is a context check, not authorization proof. The
backend must resolve membership and use workspace-scoped repository
queries.

Stock-changing operations use the existing locked-stock transaction
helper (`withLockedPantryStock`) so concurrent changes cannot silently
overwrite one another. Keep related batch, item and low-stock Shopping
List changes within the transaction where the service contract requires
it.

### PANTRY-DD-011 --- Existing Authentication and Household APIs remain unchanged

The Pantry module consumes the existing authentication session and
workspace context. It does not require teammates to change or duplicate
those APIs.

Use: - Existing bearer access token. - Existing token refresh
lifecycle. - Existing `GET /api/workspaces/context`. - Active
`workspace.id` in `X-Workspace-Id`.

------------------------------------------------------------------------

## 4. API integration contract

### 4.1 Base URL

  -----------------------------------------------------------------------------
  Environment                         Base URL
  ----------------------------------- -----------------------------------------
  Backend computer / Postman          `http://localhost:5000`

  Standard Android Studio emulator    `http://10.0.2.2:5000`

  Physical Android device on same LAN `http://<backend-computer-LAN-IP>:5000`

  Deployed backend                    HTTPS URL to be supplied later
  -----------------------------------------------------------------------------

The backend, MySQL and Redis must be running. Use HTTPS for deployed
builds.

### 4.2 Headers

All Pantry endpoints use:

``` http
Authorization: Bearer <accessToken>
X-Workspace-Id: <active workspace.id>
Accept: application/json
```

For JSON requests:

``` http
Content-Type: application/json
```

For image upload, use `multipart/form-data`. Let the HTTP client
generate the multipart boundary; do not manually hardcode the
`Content-Type` boundary.

The Pantry router sets:

``` http
Cache-Control: no-store
```

### 4.3 Response envelope

Success:

``` json
{
  "success": true,
  "message": "Operation completed successfully",
  "data": {}
}
```

Failure:

``` json
{
  "success": false,
  "message": "Request failed",
  "error": {
    "code": "VALIDATION_ERROR",
    "details": []
  }
}
```

`error.details` is optional. Use HTTP status and `error.code` for
program logic, not the English message.

Database IDs are strings. Quantities and thresholds should be treated as
decimal values and sent as strings.

### 4.4 Implemented Pantry routes

The supplied `pantry.routes.js` defines these routes. The router is
mounted under `/api/pantry`.

  ----------------------------------------------------------------------------------------------------------
  Method           Path                                           Purpose                  Successful status
  ---------------- ---------------------------------------------- -------------------- ---------------------
  GET              `/api/pantry/items`                            List/search/filter                     200
                                                                  Pantry items         

  POST             `/api/pantry/items`                            Create/reuse Pantry                    201
                                                                  item and add initial 
                                                                  batch                

  GET              `/api/pantry/items/:itemId`                    Retrieve one Pantry                    200
                                                                  item                 

  PATCH            `/api/pantry/items/:itemId`                    Update product-level                   200
                                                                  fields/threshold     

  DELETE           `/api/pantry/items/:itemId`                    Confirmed item                         200
                                                                  deletion             

  POST             `/api/pantry/items/:itemId/batches`            Add stock batch                        201

  POST             `/api/pantry/items/:itemId/consume`            Consume quantity         200; 409 if would
                                                                  using FEFO            reduce total to zero

  PATCH            `/api/pantry/items/:itemId/batches/:batchId`   Update batch                           200

  DELETE           `/api/pantry/items/:itemId/batches/:batchId`   Delete batch                           200

  POST             `/api/pantry/items/:itemId/image`              Upload or replace                      200
                                                                  image                

  DELETE           `/api/pantry/items/:itemId/image`              Remove image                           200
  ----------------------------------------------------------------------------------------------------------

Barcode lookup is a separate product lookup route:

  ------------------------------------------------------------------------------------------
  Method           Path                               Purpose              Successful status
  ---------------- ---------------------------------- ---------------- ---------------------
  GET              `/api/products/barcode/:barcode`   Open Food Facts                    200
                                                      lookup           

  ------------------------------------------------------------------------------------------

**Important route parameter:** image routes use `:itemId`, not `:id`.
Flutter must call `/items/{itemId}/image`. The backend controller must
read the validated `itemId` parameter.

### 4.5 List Pantry items

`GET /api/pantry/items`

Example:

``` http
GET /api/pantry/items?search=milk&filter=ALL&storageLocation=FRIDGE
```

Query parameters:

  -----------------------------------------------------------------------
  Parameter                           Meaning
  ----------------------------------- -----------------------------------
  `search`                            Optional partial
                                      product/ingredient/barcode search

  `filter`                            `ALL`, `EXPIRING`, or `LOW_STOCK`

  `storageLocation`                   Optional location filter: `FRIDGE`,
                                      `CUPBOARD`, `FREEZER`
  -----------------------------------------------------------------------

The Postman collection asserts that `data` contains:

``` json
{
  "items": [],
  "summary": {}
}
```

An empty `items` array is valid. `summary` contains the Pantry summary
calculated by the backend. Do not fabricate summary properties that are
not returned by the running API.

### 4.6 Create Pantry item

`POST /api/pantry/items`

Example request used in the integration collection:

``` json
{
  "name": "Semi-skimmed Milk",
  "quantity": "1.000",
  "unit": "LITERS",
  "storageLocation": "FRIDGE",
  "expiryDate": "2027-01-10",
  "minimumStock": "0.250",
  "packageQuantity": 1,
  "packageUnit": "LITERS"
}
```

Notes: - `quantity` is positive and creates the first batch. -
`minimumStock` is optional. If omitted, the backend applies the unit
default in PANTRY-DD-003. - `expiryDate` may be `null` for stock without
a recorded expiry date. - `barcode` may be supplied for a
barcode-identified item. - `unit` is one of `PIECES`, `KG`, `LITERS`,
`PACKS`. - `storageLocation` is one of `FRIDGE`, `CUPBOARD`,
`FREEZER`. - If the product identity already exists in the same
workspace, the backend reuses the Pantry item and adds a batch rather
than creating a duplicate product.

The Postman collection asserts HTTP 201 and:

``` json
{
  "item": {
    "id": "1",
    "totalQuantity": "1.000"
  },
  "addedBatchId": "1"
}
```

The example is illustrative; the actual item response contains the
serialized item fields returned by the backend.

### 4.7 Get one Pantry item

`GET /api/pantry/items/:itemId`

The response contains the item, its aggregate quantity, its batch data
and its image URL field. The Postman test accepts the serialized item at
`data.item` or directly at `data`, so Flutter should follow the actual
response returned by the backend and use one consistent parser.

Expected item concepts include: - `id` - `name` - `barcode` where
present - `unit` - `minimumStock` - `totalQuantity` - `lowStock` -
`imageUrl` - `batches` - ingredient information where linked

Do not expose `imagePublicId` in the UI. It is storage metadata used by
the backend.

### 4.8 Update Pantry item

`PATCH /api/pantry/items/:itemId`

Example used to update product information and the threshold:

``` json
{
  "name": "Semi-skimmed Milk Updated",
  "minimumStock": "2.000",
  "packageQuantity": 1,
  "packageUnit": "LITERS"
}
```

A threshold-only update can be:

``` json
{
  "minimumStock": "2.500"
}
```

The backend reconciles the low-stock task after a relevant threshold
change.

The product unit is immutable. Do not send a new unit to change an
existing product's unit.

### 4.9 Add stock batch

`POST /api/pantry/items/:itemId/batches`

Example:

``` json
{
  "quantity": "0.500",
  "storageLocation": "FRIDGE",
  "expiryDate": "2027-01-20"
}
```

The response includes the added batch ID and updated Pantry item. Adding
a batch does not create a second Pantry product and does not reset the
product's minimum-stock threshold.

### 4.10 Update stock batch

`PATCH /api/pantry/items/:itemId/batches/:batchId`

Example:

``` json
{
  "quantity": "0.750",
  "storageLocation": "CUPBOARD",
  "expiryDate": "2027-01-25"
}
```

Batch quantity must remain positive. Update the specific batch, not the
product-level aggregate directly.

### 4.11 Delete stock batch

`DELETE /api/pantry/items/:itemId/batches/:batchId`

No request body is used in the Postman collection.

The response includes the deleted batch ID, removed quantity and updated
Pantry item. Deleting a batch must leave the product's remaining stock
and low-stock state correctly reconciled. Do not leave a zero-total
Pantry item; use the confirmed item-deletion flow when removing the
final stock.

### 4.12 Consume stock

`POST /api/pantry/items/:itemId/consume`

Example:

``` json
{
  "quantity": "0.250"
}
```

Successful response includes: - `consumedQuantity` - Updated `item`

The backend applies FEFO and updates the underlying batches.

If the requested consumption would reduce the item's total to zero, the
backend returns:

-   HTTP `409`
-   `ITEM_DELETION_REQUIRED`

No stock is changed by that rejected consume request. Flutter must show
the delete confirmation and wait for the user's decision.

### 4.13 Delete Pantry item

`DELETE /api/pantry/items/:itemId`

Request:

``` json
{
  "confirm": true,
  "reason": "CONSUMED",
  "expectedTotalQuantity": "0.250"
}
```

Allowed reasons:

  -----------------------------------------------------------------------
  Reason                  Meaning                 Shopping List effect
  ----------------------- ----------------------- -----------------------
  `CONSUMED`              Item was used up        Create or preserve
                                                  replenishment task

  `REMOVED`               User intentionally      Remove eligible
                          removed the item        unclaimed automatic
                                                  low-stock task
  -----------------------------------------------------------------------

The expected total must equal the current backend total. This protects
against a stale confirmation.

Successful response fields asserted by the Postman collection include:

``` json
{
  "deleted": true,
  "itemId": "1",
  "reason": "CONSUMED",
  "removedQuantity": "0.250",
  "unit": "LITERS",
  "removedBatchCount": 1,
  "removedShoppingTasks": 0,
  "replenishmentTaskId": "12"
}
```

For `REMOVED`, the Postman test expects `replenishmentTaskId` to be
`null`.

If the expected quantity is stale, return HTTP 409
`PANTRY_QUANTITY_CHANGED`. The error details include the item ID,
expected total, current total and unit. Flutter must refresh and ask for
confirmation again.

The database deletion must commit before the stored Cloudinary image is
deleted.

### 4.14 Barcode lookup

`GET /api/products/barcode/:barcode`

Example:

``` http
GET /api/products/barcode/3017620422003
```

Barcode is a string and must not be converted to a number.

Lookup provider: Open Food Facts API v3.6.

Normalized result fields recorded for the client: - `barcode` - `name` -
`brand` - `imageUrl` - `packageSize` - `suggestedQuantity` -
`suggestedUnit` - `source` - `sourceUrl` - `attribution`

A successful provider result uses source `OPEN_FOOD_FACTS`.

The barcode lookup does not create a Pantry item. It only returns
product information for the Add Food form.

Known lookup outcomes from the Postman collection: - Valid known
barcode: HTTP 200. - Unknown product: HTTP 404 `PRODUCT_NOT_FOUND`. -
Invalid barcode format: HTTP 400 `VALIDATION_ERROR`. - External provider
outage/timeout: service error (503/504 as applicable).

### 4.15 Upload or replace Pantry image

`POST /api/pantry/items/:itemId/image`

Request: - `multipart/form-data` - File field name: `image` - JPEG, PNG
or WebP - Maximum 5 MB

No JSON body is used.

Successful response:

``` json
{
  "pantryItemId": "1",
  "imageUrl": "https://res.cloudinary.com/..."
}
```

The database also stores the Cloudinary `imagePublicId`, although the
upload response shown to the client need only return the item ID and
URL.

No file: HTTP 400 `IMAGE_REQUIRED`.\
Unsupported type: HTTP 400 `INVALID_IMAGE_TYPE`.\
Too large: HTTP 413 `IMAGE_TOO_LARGE`.\
Invalid image content: HTTP 422 `INVALID_IMAGE_FILE`.\
Cloudinary upload failure: HTTP 503 `IMAGE_UPLOAD_FAILED`.

### 4.16 Remove Pantry image

`DELETE /api/pantry/items/:itemId/image`

No request body.

Successful response:

``` json
{
  "pantryItemId": "1",
  "imageUrl": null
}
```

The backend clears `imageUrl` and `imagePublicId` and removes the
corresponding user-uploaded Cloudinary image. If no image exists, the
operation is idempotent and returns a null image URL.

------------------------------------------------------------------------

## 5. Data and validation rules

### 5.1 Product-level data versus batch-level data

  Product / Pantry item                Stock batch
  ------------------------------------ ----------------------------
  Product name                         Quantity
  Barcode                              Storage location
  Ingredient link                      Expiry date
  Unit (immutable)                     Batch ID
  Minimum-stock threshold              Belongs to one Pantry item
  Package quantity/unit                
  Image URL and Cloudinary public ID   

### 5.2 Units and precision

Known units:

-   `PIECES`
-   `KG`
-   `LITERS`
-   `PACKS`

Validation decisions: - `PIECES` and `PACKS` are whole-number
quantities. - `KG` and `LITERS` support up to three decimal places. -
Quantities must be positive. - Negative quantities are rejected. - The
backend uses scaled quantity arithmetic to avoid floating-point stock
errors. - Send decimal values as strings, for example `"0.250"`.

The unit is immutable after the Pantry item has been created.

### 5.3 Storage locations

Allowed values:

-   `FRIDGE`
-   `CUPBOARD`
-   `FREEZER`

Storage location belongs to each batch.

### 5.4 Expiry dates

-   Expiry date belongs to a batch.
-   It may be `null` when the product has no known expiry date.
-   Barcode data does not supply the actual package expiry date.
-   The user enters the date from the package.
-   `EXPIRING` includes already-expired items, items expiring today, and
    items expiring within the next three days.

### 5.5 Thresholds

-   Threshold belongs to the product, not to a batch.
-   It can be omitted on first add.
-   Backend applies the unit default.
-   User can edit later.
-   Zero disables low-stock automation.
-   Low-stock comparison is `totalQuantity <= minimumStock`.

### 5.6 Search and item identity

-   Search may match name, canonical ingredient name, aliases and
    barcode.
-   Manual item identity: workspace + name + unit.
-   Barcode item identity: workspace + barcode + unit.
-   Same identity reuses one Pantry item and adds a batch.
-   Different units create separate Pantry items.

------------------------------------------------------------------------

## 6. Important error handling

Use the structured `error.code`; do not parse the message string.

  -----------------------------------------------------------------------------------
                          HTTP Error code                       Client behaviour
  ---------------------------- -------------------------------- ---------------------
                           400 `VALIDATION_ERROR`               Show field-level
                                                                validation feedback

                           400 `IMAGE_REQUIRED`                 Ask user to
                                                                select/capture an
                                                                image or cancel
                                                                upload

                           400 `INVALID_IMAGE_TYPE`             Explain accepted
                                                                image formats

                           404 `PANTRY_ITEM_NOT_FOUND`          Refresh Pantry; item
                                                                may have been removed

                           404 `PRODUCT_NOT_FOUND`              Offer manual Add Food

                           409 `ITEM_DELETION_REQUIRED`         Show explicit delete
                                                                confirmation

                           409 `PANTRY_QUANTITY_CHANGED`        Refresh item and
                                                                request confirmation
                                                                again

                           409 `INSUFFICIENT_STOCK`             Refresh current
                                                                quantity and show
                                                                error

                           409 `STOCK_LIMIT_EXCEEDED`           Explain quantity
                                                                limit

                           413 `IMAGE_TOO_LARGE`                Ask for an image no
                                                                larger than 5 MB

                           422 `INVALID_IMAGE_FILE`             Ask for a valid
                                                                supported image

                           503 `IMAGE_UPLOAD_FAILED`            Keep item; allow
                                                                image upload retry

                           503 `IMAGE_STORAGE_NOT_CONFIGURED`   Generic service
                                                                error; do not expose
                                                                credentials

                           500 `IMAGE_UPDATE_FAILED`            Keep local state
                                                                consistent and allow
                                                                retry

                           500 `IMAGE_DELETE_FAILED`            Refresh item image
                                                                state
  -----------------------------------------------------------------------------------

Other errors may be returned by the validation middleware, database
layer or global error handler. Do not assume the table is exhaustive.

------------------------------------------------------------------------

## 7. Flutter implementation requirements

### 7.1 API client

Use the existing shared API client and authentication lifecycle.

-   Attach the access token.
-   Attach the active workspace ID on Pantry routes.
-   Refresh the token using the existing Authentication API when
    required.
-   Do not create a Pantry-specific login or token store.
-   Do not send the household ID in place of `workspace.id`.
-   Do not send `X-Workspace-Id` as a substitute for backend
    authorization.

### 7.2 State management

The backend is authoritative for: - Total quantity. - Batch state. -
Low-stock status. - Expiry status. - Shopping task reconciliation. -
Workspace authorization.

After a successful mutation: - Replace the affected item with the
returned item if supplied. - Otherwise refresh the item/list. - Refresh
the Quick Shopping List after a low-stock or deletion event. - Keep the
selected filter/search state where practical. - Do not show a stale
total after a failed mutation.

### 7.3 Create item and image sequencing

Because the image upload route requires an existing `itemId`:

1.  Let the user select/capture and preview an optional image locally.
2.  Submit `POST /api/pantry/items`.
3.  Read the created/reused item's ID from the response.
4.  If an image was selected, upload it using
    `POST /api/pantry/items/:itemId/image`.
5.  Refresh the Pantry item and display the returned image URL.
6.  If image upload fails, keep the Pantry item and let the user retry
    the image upload. Do not submit the create request again.

### 7.4 Delete confirmation and concurrency

1.  User requests a decrement that would make total quantity zero.
2.  Backend returns `ITEM_DELETION_REQUIRED`.
3.  Flutter displays the confirmation dialog.
4.  On Cancel, make no further request.
5.  On Delete, call item DELETE with `confirm`, `reason`, and the latest
    `expectedTotalQuantity`.
6.  If `PANTRY_QUANTITY_CHANGED`, refresh and show the updated total.
    Ask again; do not auto-retry.

### 7.5 Accessibility and interaction

-   Use clear names and labels for minus/plus controls.
-   Do not make a destructive action happen on a single accidental minus
    tap.
-   Use a confirmation dialog for final-item deletion.
-   Keep the Pantry list scrollable.
-   Keep Add to Pantry action fixed above the bottom navigation as
    agreed in the D2 screen design.
-   Keep camera/gallery permission denial recoverable; manual food entry
    must still work.
-   Show a placeholder if no image exists or image loading fails.

------------------------------------------------------------------------

## 8. Postman testing and verification status

The Pantry integration collection used the existing verified account. It
does not register a new account or create a new household.

The collection uses: - Existing account login. -
`GET /api/workspaces/context` to resolve the current active workspace. -
The returned `workspace.id` for `X-Workspace-Id`. - A unique run tag for
test product names.

The collection covers:

1.  Login with the existing account.
2.  Resolve active workspace.
3.  List Pantry items.
4.  Create a test Pantry item.
5.  Retrieve the item.
6.  Search and filter.
7.  Verify workspace isolation.
8.  Add a stock batch.
9.  Update a batch.
10. Consume stock.
11. Delete a batch.
12. Update item and threshold.
13. Verify LOW_STOCK filter.
14. Refresh and capture current quantity.
15. Verify duplicate low-stock task prevention after another threshold
    update.
16. Reject stale deletion quantity.
17. Lookup known barcode.
18. Reject unknown barcode.
19. Reject invalid barcode format.
20. Reject image upload without a file.
21. Upload image.
22. Replace image.
23. Remove image.
24. Upload image before item deletion.
25. Delete item with reason `CONSUMED`.
26. Confirm deleted item is not found.
27. Create an item for intentional removal.
28. Delete with reason `REMOVED`.
29. Confirm intentionally removed item is not found.
30. Reject zero initial quantity.
31. Reject unsupported image type.
32. Reject image larger than 5 MB.

**Reported result:** The developer/user confirmed that all Pantry
Postman tests were completed successfully. The collection's tests were
run using the existing account and its active workspace.

This is a report of local integration testing, not an independent
production certification. Real multi-user concurrency, device-camera
permissions and production Cloudinary configuration should still be
verified in the final deployed environment.

------------------------------------------------------------------------

## 9. Integration dependencies and boundaries

  -----------------------------------------------------------------------
  Dependency                          Pantry responsibility
  ----------------------------------- -----------------------------------
  Authentication                      Reuse existing JWT access/refresh
                                      lifecycle

  Workspace context                   Resolve active personal/household
                                      workspace

  MySQL                               Persist Pantry items and stock
                                      batches

  Redis                               Barcode lookup caching and existing
                                      supporting services

  Open Food Facts                     Product metadata lookup by barcode

  Cloudinary                          User-uploaded Pantry image storage

  Sharp                               Image
                                      validation/rotation/resizing/WebP
                                      optimization

  Shopping List                       Internal creation/reconciliation of
                                      automatic LOW_STOCK Quick tasks

  Flutter camera/gallery              Capture or select the optional
                                      Pantry item image; barcode scanning
  -----------------------------------------------------------------------

### Do not implement in this Pantry task

-   A new Authentication API.
-   A new Household or Workspace API.
-   A duplicate Shopping List task generator in Flutter.
-   Barcode-based automatic Pantry creation.
-   Automatic expiry-date inference from a barcode.
-   OCR expiry-date extraction as an existing feature.
-   A zero-quantity Pantry item.
-   A second Pantry product for every new purchase of the same identity.
-   Cloudinary deletion of externally hosted Open Food Facts images.

------------------------------------------------------------------------

## 10. Repository and implementation architecture

The supplied Pantry route file shows this sequence:

1.  Authentication middleware.
2.  Onboarding middleware.
3.  Workspace middleware.
4.  Request validation.
5.  Pantry controller.
6.  Pantry service.
7.  Workspace-scoped repository/model operations.

The Pantry route file includes: - `pantryItemParamsSchema` -
`pantryBatchParamsSchema` - `createPantryItemSchema` -
`pantryQuerySchema` - `addPantryBatchSchema` - `consumeQuantitySchema` -
`updatePantryBatchSchema` - `updatePantryItemSchema` -
`deletePantryItemSchema`

The image route uses: - `uploadPantryImage` middleware. -
`pantryImageController`. - `pantryImageService`. -
`pantryItemRepository`.

The supplied image service configures Cloudinary from: -
`CLOUDINARY_CLOUD_NAME` - `CLOUDINARY_API_KEY` - `CLOUDINARY_API_SECRET`

Never put these credentials in Flutter or commit the real `.env` file.

The Pantry item repository includes the Ingredient and PantryBatch
associations for item reads. The item repository is workspace-scoped and
orders list results by name then ID.

Stock-changing services use transaction and row-locking logic. Preserve
this architecture rather than writing direct model queries in
controllers.

------------------------------------------------------------------------

## 11. Handover checklist for the Flutter teammate

-   [ ] Read this document fully before implementing.
-   [ ] Read the existing Authentication API and Household/Workspace API
    documents for their own contracts.
-   [ ] Confirm onboarding is complete through
    `GET /api/workspaces/context`.
-   [ ] Use the active `workspace.id`, not household ID.
-   [ ] Implement Pantry list, search and filters.
-   [ ] Implement manual Add Food.
-   [ ] Implement barcode prefill with user confirmation and manual
    expiry entry.
-   [ ] Implement optional camera/gallery image selection with preview,
    replace and remove.
-   [ ] Create the Pantry item first, then upload the optional image
    using its returned `itemId`.
-   [ ] Display aggregate quantity while respecting batch-level expiry
    and storage.
-   [ ] Implement batch addition and editing.
-   [ ] Implement FEFO consumption behaviour from the API.
-   [ ] Show the delete confirmation when consumption would reduce total
    stock to zero.
-   [ ] Send `expectedTotalQuantity` and the correct deletion reason.
-   [ ] Refresh Quick Shopping List after low-stock changes.
-   [ ] Prevent duplicate automatic low-stock tasks in the client;
    backend remains authoritative.
-   [ ] Handle image, barcode, validation, workspace and stale-quantity
    errors.
-   [ ] Test personal workspace and household workspace behaviour.
-   [ ] Do not change Authentication or Household API contracts without
    agreement.

------------------------------------------------------------------------

## 12. Copy-paste context for a teammate's ChatGPT

Use the following prompt together with this document:

> We are implementing the Flutter frontend for the MISE Smart Pantry &
> Cooking application. The attached
> `MISE_Pantry_Module_API_and_Development_Handover.md` is the agreed
> Pantry module specification and decision log.
>
> Read the complete document before proposing code. Follow the existing
> backend API paths, request bodies, response conventions, workspace
> header and business rules exactly. Do not invent endpoints or change
> backend contracts.
>
> Reuse the existing Authentication and Household/Workspace APIs. The
> user must complete onboarding before accessing the Pantry tab. Resolve
> the active workspace from `GET /api/workspaces/context` and send its
> `workspace.id` in `X-Workspace-Id` for Pantry requests.
>
> Preserve all Pantry decisions: item identity and batch model, optional
> minimum-stock threshold and unit defaults, low-stock comparison using
> `<=`, automatic Quick Shopping List reconciliation and duplicate
> prevention, FEFO consumption, zero-quantity deletion confirmation,
> barcode lookup as prefill only, manual expiry entry, optional
> camera/gallery image upload to Cloudinary, and workspace isolation.
>
> Do not create automatic Shopping List tasks in Flutter. The backend
> owns that integration. Do not create duplicate Pantry items for the
> same product identity. Do not allow the minus stepper to leave an item
> at zero. Do not create a Pantry item twice if image upload fails.
>
> Work incrementally, one concrete and testable task at a time. Give
> exact file paths and complete code for the requested task. Keep code
> clean and do not add explanatory comments unless asked. Wait for the
> developer to confirm completion and testing before moving to the next
> task.

------------------------------------------------------------------------

## 13. Source and confidence notes

This handover combines: - The supplied `pantry.routes.js` route
definitions. - The supplied `pantryItem.repository.js` repository
structure. - The supplied `pantryImage.service.js` Cloudinary and Sharp
implementation. - The Pantry Postman integration collection used during
the module. - The recorded product decisions made during Pantry
development. - The original MISE D1/D2 Pantry user flow and screen
decisions.

The API route table is based on the supplied route file and Postman
collection. Product decisions are recorded as agreed behaviour. Where a
response property is not fully specified by the supplied source, this
document describes the tested top-level shape and tells the client not
to invent nested fields. The live backend validators, controllers and
serializers remain the final authority if a field-level discrepancy is
discovered.

**Do not silently change this document when implementation changes.**
Update the relevant decision, endpoint, request/response example and
Postman test together, and communicate the change to every teammate
integrating the Pantry module.
