# EventNest Fixes Summary

This document summarizes the fixes and feature work completed on the Rails API without changing the core event, order, or payment business flows.

## What Was Fixed

### 1. Rails app bootstrapping

The repository was missing core Rails boot files and runtime support files. These were added so the application can boot and the test suite can run:

- `config/boot.rb`
- `config/application.rb`
- `config/environment.rb`
- `config/environments/*`
- `config.ru`
- `bin/rails`
- `Rakefile`
- `spec/spec_helper.rb`

Supporting runtime classes were also added so model callbacks no longer fail during normal app execution:

- `app/jobs/search_index_job.rb`
- `app/jobs/crm_sync_job.rb`
- `app/mailers/user_mailer.rb`

### 2. Event authorization bug

The most critical security issue was that authenticated attendees could create organizer-owned events.

This was fixed in `app/controllers/api/v1/events_controller.rb`:

- only `organizer` and `admin` can create events
- only the owning organizer or an admin can update/delete an event

This fix was validated with before/after live `curl` proof and request specs.

### 3. Environment and test setup fixes

Several setup issues were corrected so the app works reliably in the local investigation environment:

- fixed database configuration issues in `config/database.yml`
- improved JWT secret fallback handling in authentication code
- restored the full schema in `db/schema.rb`
- ensured the app and tests run under Ruby `3.2.2`

## New Feature: Event Bookmark (Wishlist)

The following bookmark feature was added without changing existing event/order logic:

### Data model

- new `Bookmark` model
- database-level uniqueness constraint on `user_id + event_id`
- associations added on `User` and `Event`

### API endpoints

- `POST /api/v1/events/:event_id/bookmark`
- `DELETE /api/v1/events/:event_id/bookmark`
- `GET /api/v1/bookmarks`

### Authorization rules

- only attendees can create/remove/list bookmarks
- organizers cannot bookmark events
- bookmark counts are visible only to the owning organizer on event responses

### Edge cases covered

- duplicate bookmark requests are rejected
- unauthorized requests return the appropriate error
- organizer-only visibility of bookmark counts is enforced

## Test Coverage

Coverage was added for:

- event authorization rules
- bookmark happy paths
- duplicate bookmark rejection
- unauthorized bookmark access
- organizer-only bookmark count visibility

Current result:

```text
48 examples, 0 failures
```

## How To Run

Use the project Ruby and Bundler versions:

```bash
cd /Users/vivek/Downloads/Assesment/eventnest-assessment-
export RBENV_VERSION=3.2.2
export DATABASE_HOST=/tmp
export DATABASE_PORT=5433
export DATABASE_USER=vivek
```

Load the schema:

```bash
~/.rbenv/shims/bundle exec ./bin/rails db:create db:schema:load
~/.rbenv/shims/bundle exec ./bin/rails db:create db:schema:load RAILS_ENV=test
```

Run tests:

```bash
~/.rbenv/shims/bundle exec rspec
```

Start the server:

```bash
SECRET_KEY_BASE=devsecret ~/.rbenv/shims/bundle exec ./bin/rails server -b 127.0.0.1 -p 3001
```

## Reference

- Review and proof details: `REVIEW.md`
