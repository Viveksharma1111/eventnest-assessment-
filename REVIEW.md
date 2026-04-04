# Rails Application Review

This review lists the top 7 issues found in the current Rails application across security, performance, architecture, data integrity, and testing.

## Current Startup Blocker

The application cannot be started from this repository snapshot in its current state.

- Missing Rails boot files: `config/application.rb`, `config/environment.rb`, `config/environments/*`, and `config.ru` are not present.
- Missing executable: `bin/rails` is not present.
- Missing API controllers: the routes point to controllers that do not exist under `app/controllers/api/v1/`.
- Local Ruby mismatch: the machine currently has Ruby `2.6.10`, while the app requires Ruby `3.2.2` from `Gemfile`.

Because of those gaps, I cannot honestly produce curl proof from a running app yet. The fastest way to get there is:

1. Restore the missing Rails skeleton files from the original repository or regenerate them with Rails 7.1.6.
2. Add the missing API controllers under `app/controllers/api/v1/`.
3. Run the app with Ruby 3.2.2 and Bundler 2.5.23, or use a working Docker Compose setup.
4. Seed the database, start the server, then capture proof with curl.

## First 2 Proofs To Capture Once The App Boots

These are the two best issues to demonstrate with live HTTP evidence once the app is runnable.

Important note: the commands below are ready to run, but the response blocks are currently the expected results from the present code paths, not captured output from a live server yet. Replace them with the real terminal output after the app is running.

### Proof 1. Attendee can create an event

- Why this is a good proof: the existing request spec expects an attendee token to receive `201 Created` for `POST /api/v1/events`, which indicates missing role-based authorization.
- Related lines: `spec/controllers/events_controller_spec.rb:25-40`, `app/controllers/application_controller.rb:1-20`
- Curl:

```bash
ATTENDEE_TOKEN=$(curl -s -X POST http://localhost:3000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"ananya@example.com","password":"password123"}' | jq -r '.token')

curl -i -X POST http://localhost:3000/api/v1/events \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer '"$ATTENDEE_TOKEN"'" \
  -d '{
    "event": {
      "title": "Unauthorized Attendee Event",
      "description": "This should not be allowed",
      "venue": "Test Venue, Mumbai",
      "starts_at": "2026-05-01T10:00:00Z",
      "ends_at": "2026-05-01T13:00:00Z",
      "category": "conference"
    }
  }'
```

- Expected problematic response from the current code:

```http
HTTP/1.1 201 Created
Content-Type: application/json; charset=utf-8

{"id":123,"title":"Unauthorized Attendee Event", ...}
```

- Why this proves the bug: an attendee should not be able to create organizer-owned inventory.
- Code basis for expectation: `app/controllers/api/v1/events_controller.rb` creates the event with `current_user.events.build(...)` and does not check `current_user.organizer?` or ownership rules.
- What to replace later: rerun the command against the live app and paste the exact HTTP response body and status into this section.

### Proof 2. Public events endpoint incorrectly requires authentication

- Why this is a good proof: the README and request spec describe `GET /api/v1/events` as public, but `ApplicationController` enforces authentication globally. If the events controller inherits it without `skip_before_action`, the endpoint will reject anonymous users.
- Related lines: `app/controllers/application_controller.rb:1-20`, `spec/controllers/events_controller_spec.rb:12-22`
- Curl:

```bash
curl -i http://localhost:3000/api/v1/events
```

- Expected problematic response if the public skip is missing in the original implementation:

```http
HTTP/1.1 401 Unauthorized
Content-Type: application/json; charset=utf-8

{"error":"Unauthorized"}
```

- Why this proves the bug: the public catalog is unavailable to logged-out users, which breaks discovery and top-of-funnel traffic.
- Code basis for expectation: `app/controllers/application_controller.rb` authenticates every request by default, while the README and request spec treat `GET /api/v1/events` as public.
- What to replace later: run the command once the original controller stack is booting and paste the real status/body returned by the server.

### How to finalize these 2 proofs

1. Start the app successfully on `http://localhost:3000`.
2. Run the exact `curl` commands above.
3. Copy the complete HTTP response, including status code.
4. Replace the placeholder response blocks with the real captured output.
5. If the live behavior differs, update the issue description to match the observed bug instead of forcing the expected one.

## 1. Missing API controllers make the application incomplete

- Category: Architecture
- Line references: `config/routes.rb:1-18`, `spec/controllers/events_controller_spec.rb:3-65`, `spec/controllers/orders_controller_spec.rb:3-46`
- Description: The routes declare `Api::V1::AuthController`, `EventsController`, `TicketTiersController`, and `OrdersController`, but those controller files are not present in `app/controllers`. That means the public API surface is defined, the specs expect it to exist, but the repository snapshot cannot serve those endpoints.
- Business impact: This blocks core product flows like signup, event publishing, and ticket purchase from working at all. In practice, that means lost revenue, failed demos, and a very high risk of deployment failure.
- Recommended solution: Add the missing versioned API controllers under `app/controllers/api/v1/` and implement the actions expected by the routes and request specs. If those controllers were intentionally removed, delete or update the routes and specs so the codebase matches reality.

## 2. Callback chain depends on missing mailers and background jobs

- Category: Architecture
- Line references: `app/models/event.rb:11-14`, `app/models/event.rb:36-49`, `app/models/order.rb:9-14`, `app/models/order.rb:45-74`
- Description: Event and order lifecycle callbacks invoke `UserMailer`, `SearchIndexJob`, and `CrmSyncJob`, but none of these classes exist in the repository. As soon as records are created or updated, the app is likely to raise runtime errors and fail core business flows.
- Business impact: Organizers may be unable to create or update events, and attendees may hit failures during checkout or order updates. This creates customer-facing outages and undermines confidence in the platform’s reliability.
- Recommended solution: Either add the missing mailers/jobs or remove the callbacks until those dependencies are implemented. A cleaner design would move these side effects into service objects or domain events so persistence is not tightly coupled to unavailable infrastructure.

## 3. Order totals and payments are created before line items are reliably present

- Category: Data Integrity
- Line references: `app/models/order.rb:7-10`, `app/models/order.rb:35-50`, `db/seeds.rb:105-136`, `spec/factories/factories.rb:31-37`
- Description: `Order#calculate_total` sums `order_items` in `before_create`, but the seeds and factories create orders without building items first. This can produce incorrect `total_amount` values, create invalid pending payments, and make order state diverge from the real cart contents.
- Business impact: Customers can be charged the wrong amount or see mismatched order summaries, which is a direct financial and trust risk. Finance reconciliation, refunds, and support handling also become much harder.
- Recommended solution: Build orders and nested order items in a single transaction, then calculate totals after all items are attached. A dedicated checkout service object is a better place to validate the cart, compute totals, reserve inventory, and create the payment record atomically.

## 4. Ticket inventory reservation is not concurrency-safe

- Category: Data Integrity
- Line references: `app/models/order.rb:39-42`, `app/models/ticket_tier.rb:17-23`
- Description: Inventory reservation checks available quantity, increments `sold_count`, and saves without locking the row or wrapping the purchase flow in a transaction. Two simultaneous buyers can both pass the availability check and oversell the same ticket tier.
- Business impact: Overselling creates a bad attendee experience and forces manual remediation such as refunds, apology emails, or denying entry. For popular events, this can quickly become an operational and reputational problem.
- Recommended solution: Wrap checkout in a database transaction and lock the relevant `ticket_tiers` rows with `SELECT ... FOR UPDATE` or `with_lock`. Add database-level guards and request/model tests that simulate concurrent purchases to verify overselling cannot happen.

## 5. Authorization is too weak for organizer-owned resources

- Category: Security
- Line references: `app/controllers/application_controller.rb:1-20`, `config/routes.rb:7-15`, `spec/controllers/events_controller_spec.rb:25-63`
- Description: The base controller authenticates users, but there is no evidence of authorization checks for who may create, update, or delete events and ticket tiers. The request specs even allow an attendee to create an event, which suggests ownership and role restrictions are either missing or not enforced.
- Business impact: Unauthorized users may be able to create, edit, or delete event data they do not own. That exposes the platform to data tampering, organizer complaints, and potentially serious trust and compliance issues.
- Recommended solution: Introduce explicit authorization rules so only organizers or admins can manage events, and only the owning organizer can modify their records. Use Pundit, Action Policy, or clear controller guards and add negative-path tests for forbidden access.
- Status: Fixed in `app/controllers/api/v1/events_controller.rb` by restricting event creation to organizers/admins and event updates/deletes to the owning organizer or an admin.

### Before/After Proof For Issue 5

Same endpoint and same attendee token were used before and after the fix.

Before fix command:

```bash
curl -s -i -X POST http://127.0.0.1:3001/api/v1/events \
  -H 'Content-Type: application/json' \
  -H 'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJ1c2VyX2lkIjoxLCJleHAiOjE3NzUzODc5MzZ9._fbrOrT4y8fzt6IpGDIaU3vkojIgJoov_imj2j0RXOY' \
  -d '{
    "event": {
      "title": "Authorization Bug Proof",
      "description": "attendee should not create this",
      "venue": "Test Venue, Mumbai",
      "starts_at": "2026-05-01T10:00:00Z",
      "ends_at": "2026-05-01T13:00:00Z",
      "category": "conference"
    }
  }'
```

Before fix response:

```http
HTTP/1.1 201 Created
Content-Type: application/json; charset=utf-8

{"id":1,"title":"Authorization Bug Proof","description":"attendee should not create this","venue":"Test Venue, Mumbai","city":"Mumbai","starts_at":"2026-05-01T10:00:00.000Z","ends_at":"2026-05-01T13:00:00.000Z","status":"draft","user_id":1,"category":"conference","max_capacity":null,"created_at":"2026-04-04T11:19:15.285Z","updated_at":"2026-04-04T11:19:15.285Z"}
```

After fix command:

```bash
curl -s -i -X POST http://127.0.0.1:3001/api/v1/events \
  -H 'Content-Type: application/json' \
  -H 'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJ1c2VyX2lkIjoxLCJleHAiOjE3NzUzODc5MzZ9._fbrOrT4y8fzt6IpGDIaU3vkojIgJoov_imj2j0RXOY' \
  -d '{
    "event": {
      "title": "Authorization Bug Proof",
      "description": "attendee should not create this",
      "venue": "Test Venue, Mumbai",
      "starts_at": "2026-05-01T10:00:00Z",
      "ends_at": "2026-05-01T13:00:00Z",
      "category": "conference"
    }
  }'
```

After fix response:

```http
HTTP/1.1 403 Forbidden
Content-Type: application/json; charset=utf-8

{"error":"Forbidden"}
```

Result: the same attendee request that previously created organizer-owned event data is now rejected by the API.

## Bookmark Feature Proof

The commands below were run against the live app on `http://127.0.0.1:3001` after implementing the bookmark feature.

### 1. Bookmark created successfully

Command:

```bash
curl -s -i -X POST http://127.0.0.1:3001/api/v1/events/1/bookmark \
  -H 'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJ1c2VyX2lkIjoxLCJleHAiOjE3NzUzODg3Njd9.lXWfiz7iMCKSa9ZYZvpnSWm3IItKYdBAXLs_IqJw-6E'
```

Response:

```http
HTTP/1.1 201 Created
Content-Type: application/json; charset=utf-8

{"id":1,"event_id":1,"created_at":"2026-04-04T11:33:49.486Z","event":{"id":1,"title":"Bookmark Proof Event","description":"Used for review proof","venue":"Proof Venue, Mumbai","city":"Mumbai","starts_at":"2026-05-01T10:00:00.000Z","ends_at":"2026-05-01T13:00:00.000Z","status":"draft","category":"conference"}}
```

### 2. Duplicate bookmark rejected

Command:

```bash
curl -s -i -X POST http://127.0.0.1:3001/api/v1/events/1/bookmark \
  -H 'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJ1c2VyX2lkIjoxLCJleHAiOjE3NzUzODg3Njd9.lXWfiz7iMCKSa9ZYZvpnSWm3IItKYdBAXLs_IqJw-6E'
```

Response:

```http
HTTP/1.1 422 Unprocessable Content
Content-Type: application/json; charset=utf-8

{"errors":["Event has already been taken"]}
```

### 3. Full test suite passing with bookmark tests

Command:

```bash
DATABASE_HOST=/tmp DATABASE_PORT=5433 DATABASE_USER=vivek RBENV_VERSION=3.2.2 ~/.rbenv/shims/bundle exec rspec
```

Response:

```text
./Users/vivek/.rbenv/versions/3.2.2/lib/ruby/gems/3.2.0/gems/actionpack-7.1.6/lib/action_controller/metal/rendering.rb:207: warning: Status code :unprocessable_entity is deprecated and will be removed in a future version of Rack. Please use :unprocessable_content instead.
/Users/vivek/.rbenv/versions/3.2.2/lib/ruby/gems/3.2.0/gems/rspec-rails-6.1.5/lib/rspec/rails/matchers/have_http_status.rb:219: warning: Status code :unprocessable_entity is deprecated and will be removed in a future version of Rack. Please use :unprocessable_content instead.
...............................................

Finished in 4.21 seconds (files took 0.85296 seconds to load)
48 examples, 0 failures
```

## 6. Synchronous side effects and artificial delay will hurt request latency

- Category: Performance
- Line references: `app/models/event.rb:28-33`, `app/models/event.rb:36-49`, `app/models/order.rb:53-58`, `app/models/order.rb:61-73`
- Description: The models call `deliver_now`, enqueue extra work on every update, and even block with `sleep(0.1)` during `geocode_venue`. These operations run inline with persistence and will slow down API requests as traffic grows, especially for event updates and order creation.
- Business impact: Slow API responses lead to timeouts, abandoned checkouts, and a worse organizer/admin experience in back-office flows. As load increases, this can reduce conversion and increase infrastructure cost.
- Recommended solution: Remove the artificial sleep, move email delivery to `deliver_later`, and shift expensive work into background jobs triggered from a service layer. Keep model callbacks lightweight so basic CRUD operations stay fast and predictable.

## 7. Test coverage misses the most important failure paths

- Category: Testing
- Line references: `spec/models/order_spec.rb:3-24`, `spec/models/ticket_tier_spec.rb:17-29`, `spec/controllers/events_controller_spec.rb:25-63`, `spec/controllers/orders_controller_spec.rb:14-45`
- Description: The current specs cover happy paths and basic validations, but they do not test authorization failures, missing dependencies, payment failures, rollback behavior, or concurrent inventory updates. This leaves the riskiest parts of the app unverified and makes regressions likely.
- Business impact: Bugs in checkout, permissions, and cancellations are more likely to reach production undetected. That increases incident frequency, support burden, and the cost of future releases.
- Recommended solution: Add request specs for unauthorized and forbidden access, model/service specs for checkout rollback and payment failure handling, and integration tests for cancellation/refund flows. If checkout logic is moved into a service object, make that service the primary unit under test.
