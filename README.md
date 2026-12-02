# Spens

A personal finance and budgeting app for francophone Africa, in French and English. Live at **[spens.me](https://spens.me)**.

## What it does

- **Quick add**: type or dictate a phrase like `taxi 2000` or `prêté 5000 à Jean` and it becomes an expense, income, transfer or debt entry.
- **Accounts and transactions**: cash, bank, mobile money and savings accounts. Income, expenses and transfers (with fees) update balances.
- **Budgets**: monthly plans per category, with optional rollover, and planned vs. actual spending for each category and month.
- **Savings goals**: a target amount and date on an account, with deposits and progress.
- **Debts**: money lent and borrowed, per person, with repayments, write-offs and netting what two people owe each other.
- **Statement import**: upload screenshots or PDFs of a bank or mobile-money statement, review the lines it found, save them, and undo the import if needed.
- **Shared spaces**: separate spaces (personal, household, business), each with its own currency, and email invitations to share a space with other people.
- **Analyses**: spending by category and spending patterns over a chosen period.
- **Daily reminder**: an optional evening reminder by web push or email, sent at each member's local time.
- Sign-in with a one-time code by email (no passwords), and a guided onboarding.

## How it's built

| Layer | Technology |
|---|---|
| Framework | Ruby on Rails 8.1, Ruby 3.3 |
| Frontend | Hotwire (Turbo, Stimulus), importmap, ViewComponent |
| Styling | Tailwind CSS |
| Mobile | Hotwire Native Android app, in a separate repo: [daviddossou/spens-android](https://github.com/daviddossou/spens-android) |
| Database | PostgreSQL 16, UUID primary keys |
| Background jobs | Solid Queue in production (running inside Puma, with recurring jobs). Sidekiq + Redis in local development |
| Cache / errors | Solid Cache, Solid Cable, Solid Errors |
| AI | Anthropic Claude API (Haiku) for quick-add phrases the rules can't read, and for reading statement images and PDFs |
| Auth | Devise + custom email OTP, Cloudflare Turnstile |
| Email / analytics | Brevo, PostHog, Meta Pixel + Conversions API |
| Tests | RSpec, FactoryBot, shoulda-matchers, SimpleCov. Vitest + jsdom for Stimulus controllers |
| Quality | RuboCop, Brakeman, `importmap audit` |
| Deployment | Docker, Kamal 2, GitHub Actions, GitHub Container Registry |

## Technical highlights

### Rule-first natural-language entry, with an AI fallback

**Problem:** turn a short phrase, often dictated, with spelled-out numbers and little punctuation, in French or English, into a correct transaction. Do it without paying for a model call on every entry.

**Approach:**
- A deterministic parser reads the kind (expense, income, transfer, debt), the amount, the fee, the date, the account, the category and the person.
- A coordinator calls Claude only when the rules are not confident **and** the missing piece is something a model can supply. If the rules already found a transfer, or a debt with a known person, the rest is the user's choice, so no call is made.
- The live preview, which updates as the user types, always runs on rules only (`ai: false`).
- The model answers through tool use (strict JSON). Its category is checked against the app's own taxonomy, so it can't invent one. If no API key is configured, the feature runs on rules only, which is the case in development, test and CI.
- Usage teaches the rules:
  - When a user edits a parsed entry, the correction becomes a vocabulary entry for that space, active right away.
  - When the model rescues a phrase, what it found is saved as a *candidate* alias or keyword. The rules use it only after an admin approves it, so the next similar phrase needs no model call.

**Where to look:**
- [`app/services/quick_entry/coordinator.rb`](app/services/quick_entry/coordinator.rb), [`parser.rb`](app/services/quick_entry/parser.rb) and [`anthropic_parser.rb`](app/services/quick_entry/anthropic_parser.rb)
- [`correction_learner.rb`](app/services/quick_entry/correction_learner.rb) and [`ai_assist_learner.rb`](app/services/quick_entry/ai_assist_learner.rb)
- [`app/models/concerns/learnable.rb`](app/models/concerns/learnable.rb)
- [`app/javascript/controllers/dictation_controller.js`](app/javascript/controllers/dictation_controller.js), which uses the browser's own speech recognition, so no audio is sent to the server.

### Money and amounts

**Problem:** people type amounts as `12,50`, `1 250,50`, `1.250,50` or `1,250.50`, and repeated arithmetic must not leave sub-cent noise in balances.

**Approach:**
- Amounts are stored as `decimal(15,2)`.
- Each space has a single currency (XOF by default).
- An `AmountInput` concern normalizes typed amounts before casting. A lone separator followed by exactly three digits is read as a thousands separator.
- A `RoundsMoney` concern rounds declared money columns to two decimals before every save.
- Balance and debt side effects are applied by one ledger service: an edit reverses the old effect and then applies the new one.

**Where to look:** [`app/models/concerns/amount_input.rb`](app/models/concerns/amount_input.rb), [`rounds_money.rb`](app/models/concerns/rounds_money.rb), [`app/services/transaction_ledger.rb`](app/services/transaction_ledger.rb)

### Shared spaces and access control

**Problem:** several people can share a space, and a user must never see another space's data.

**Approach:**
- Users join spaces through `Membership`, and invitations use a secure token.
- The current space is always looked up through `current_user.spaces`.
- Every record lookup goes through the current space's associations (`current_space.transactions.find(...)`), so an ID from another space returns a 404.
- Request specs cover cross-space access.
- Sign-up, sign-in and code verification are rate-limited with Rails `rate_limit`, and sign-up and sign-in are also protected with Cloudflare Turnstile.
- Admin actions, impersonation included, are written to an audit log.

**Where to look:** [`app/controllers/concerns/space_scoping.rb`](app/controllers/concerns/space_scoping.rb), [`app/models/membership.rb`](app/models/membership.rb), [`app/controllers/invitations_controller.rb`](app/controllers/invitations_controller.rb)

### One Rails app for web and Android

**Problem:** ship a native Android app without maintaining a second front end.

**Approach:**
- The Android app is a Hotwire Native shell around the same Rails views.
- Rails serves a path configuration that tells the app which URLs open as modal sheets (forms, auth) and which replace the back stack (onboarding).
- Requests from the native app are detected by user agent, so layouts can adapt and the browser-version check is skipped for the WebView.
- On the web, the app is also an installable PWA, with a service worker that receives push notifications.

**Where to look:** [`app/controllers/path_configuration_controller.rb`](app/controllers/path_configuration_controller.rb), [`app/controllers/concerns/turbo_native.rb`](app/controllers/concerns/turbo_native.rb), [spens-android](https://github.com/daviddossou/spens-android)

### Statement import with a replayable AI read

**Problem:** many users have no bank export, only screenshots or PDFs of mobile-money histories.

**Approach:**
- Each capture is read in a background job by a Claude vision model using tool use. The raw output, the token usage and the duration are stored as they are.
- The app's own rules then classify the lines, flag duplicates and pick categories, reusing the quick-add parser. Because the rules run after the read, a stored read can be processed again without a new model call.
- A save can be undone.
- A recurring job deletes uploaded captures after 90 days.

**Where to look:** [`app/services/statement_imports/`](app/services/statement_imports/), [`app/jobs/statement_imports/`](app/jobs/statement_imports/)

### Background jobs and recurring work

**Approach:**
- Network calls and slow work run off the request thread: Meta and Brevo sync, welcome emails, statement reads, and quick-entry learning.
- In production, Solid Queue runs inside Puma, so the app needs no separate worker or Redis. Recurring jobs send the hourly reminder dispatch (each member gets it at their own local hour), purge old captures, and clean up finished jobs.

**Where to look:** [`config/recurring.yml`](config/recurring.yml), [`app/jobs/`](app/jobs/), [`app/services/reminders/`](app/services/reminders/)

### Privacy-aware marketing tracking

**Problem:** measure ad campaigns without sending events before consent or leaking personal or financial data.

**Approach:**
- Every Meta event, whether sent from the browser or from the server, is gated on a marketing-consent cookie.
- Event IDs are generated on the server and shared by the Pixel and the Conversions API call, so Meta deduplicates them. The browser beacon names which pending event fired, but never supplies the ID.
- Email, phone, user ID and country are normalized and SHA-256 hashed. No financial data enters the payload.
- Sends go through a background job, and a Meta outage never raises in a user-facing flow.

**Where to look:** [`app/controllers/concerns/meta_tracking.rb`](app/controllers/concerns/meta_tracking.rb), [`app/services/meta.rb`](app/services/meta.rb), [`app/controllers/meta_events_controller.rb`](app/controllers/meta_events_controller.rb)

### Other structure worth a look

- **Form objects** ([`app/forms/`](app/forms/)) keep validation and multi-model persistence out of controllers.
- **Service objects** ([`app/services/`](app/services/)) hold business logic.
- **ViewComponent** ([`app/components/`](app/components/)) is used for all UI primitives. Every component has a preview at `/rails/view_components`.
- **i18n**: routes are scoped by locale (`/fr/...`, `/en/...`), with locale files in `config/locales/en` and `config/locales/fr`.
- **Deploy-time tasks**: one-off data tasks run after each deploy through `release:run_after`, instead of backfilling inside migrations.

## Tests

- **3,148 RSpec examples** in 277 spec files: models, form objects, services, jobs, mailers, request specs, ViewComponent specs, middleware and rake tasks. There are no browser-driven system specs.
- **94 Vitest tests** (31 files) for Stimulus controllers and JS helpers, run in jsdom.
- FactoryBot factories live in [`spec/factories/`](spec/factories/), and shared examples and helpers in [`spec/support/`](spec/support/).
- External APIs (Anthropic, Meta, Brevo, PostHog) are disabled or stubbed in tests, so the suite never makes network calls.
- CI runs RSpec, Vitest, RuboCop, Brakeman and `importmap audit` on every pull request.

Commands are in [Getting started](#getting-started).

## Getting started

### Prerequisites

- Docker with Docker Compose
- Node.js 22 (see `.nvmrc`), only for the JavaScript tests

No credentials are needed to run the app locally. Anthropic, Meta, Brevo, PostHog, web push and Turnstile all stay off when their keys are absent, and quick add then runs on rules only.

### Run the app

```bash
git clone https://github.com/daviddossou/spens.git
cd spens
cp .env.example .env
./bin/docker-manage up
```

On boot, the `web` container installs gems, prepares and seeds the database, builds Tailwind and starts Rails. The app is then available at **http://localhost:3002**.

To sign in, create an account and open **http://localhost:3002/letter_opener** to read the one-time code. In development, emails are captured there and not sent.

`.env.example` lists the local variables. `NGROK_AUTHTOKEN` is only needed for the optional ngrok tunnel. To try the AI fallback locally, add `ANTHROPIC_API_KEY=<your-key>` to `.env`.

### Run the tests

With the containers running:

```bash
# First time only: create the test database
docker compose exec -e RAILS_ENV=test \
  -e DATABASE_URL=postgresql://postgres:password@db:5432/spens_test \
  web bin/rails db:test:prepare

# Ruby specs
./bin/docker-manage test
./bin/docker-manage test spec/services/quick_entry   # one folder or file

# JavaScript specs (Node 22)
npm ci
npm run test:javascript
```

### Other useful commands

| Command | Purpose |
|---|---|
| `./bin/docker-manage console` | Rails console |
| `./bin/docker-manage migrate` | Run migrations |
| `./bin/docker-manage rubocop` | Lint |
| `./bin/docker-manage logs` | Follow web logs |
| `./bin/docker-manage down` | Stop everything |

## Deployment

- **CI/CD:** GitHub Actions ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) runs the tests, lint and security scans on every pull request. On a merge to `main`, once every job is green, it deploys with Kamal. The deploy is skipped if `main` has already moved on, so an older commit never overwrites a newer one. After the deploy, CI runs the post-deploy data tasks.
- **Runtime:**
  - A single Docker image built from the production [`Dockerfile`](Dockerfile) and pushed to GitHub Container Registry.
  - Thruster in front of Puma, with Solid Queue running inside Puma.
  - kamal-proxy for TLS.
  - PostgreSQL 16 as a Kamal accessory.
- **Secrets** come from Rails encrypted credentials and CI secrets, never from the repo. [`.kamal/secrets`](.kamal/secrets) only reads environment variables, and the server address and SSH user are read from the environment too (`SPENS_SERVER_IP`, `SPENS_SSH_USER`).

Configuration: [`config/deploy.yml`](config/deploy.yml).

## Author

Built and maintained by David Dossou — [djidenou.com](https://djidenou.com)
