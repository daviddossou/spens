# AGENTS.md — Spens

## Git

- The remote is `daviddossou`, not `origin`. Before branching: `git fetch daviddossou`, fast-forward `main`, then branch off it.
- When quoting a UI string on GitHub, use the English locale value.
- A PR stacked on another branch must target `main` before it is merged. If its base PR is already merged, retarget it first; merged into a merged branch, it never reaches `main`.
- After a merge, check the commit is on `main`: `git merge-base --is-ancestor <sha> daviddossou/main`.

## Commands

- Run app commands through Docker (`docker compose exec`). The app is served on the host port `docker compose port web 3000` prints, not 3000.
- Take UI screenshots with `.impeccable/browser/shoot.mjs` (`shoot-desktop.mjs` for the admin), which gets past the OTP login. Set `SPENS_BASE` to the app's port.
- Migrations re-annotate unrelated models and specs: restore those files (`git checkout`) so only the real change is committed.
- RuboCop can't parse ERB: lint Ruby files only, and leave `db/schema.rb` out.
- Test upgrades on the real prod image on an internal Docker network before deploying.

## Infrastructure

- New hostnames must go through the Cloudflare proxy. Ports 80/443 on the shared Hetzner box only accept Cloudflare traffic.
- For `release:run_after` cleanup, check prod yourself (deploy job logs or SSH).

## Code

- Every `<select>` uses TomSelect through the `searchable-select` controller (`lazy-select` for very large lists).

## Product behavior

- Guesses only prefill. Whatever the parser, AI or learned keywords guess must never hide, disable or lock a choice. Only the page the form was opened from can pin something.
- Track every step of a feature in PostHog: what users bring, how well the system does, what they correct. Counts and categories only, never amounts, labels or file names. List the events in the PR.
- Everything we build must be trackable. Plan the tracking before building, as part of the design: every screen, button, link and exit gets an event. A link that leaves Spens (WhatsApp, store, partner) goes through a Spens redirect (e.g. `spens.me/whatsapp-group`) that records the click first.
- The PostHog host stays `us.i.posthog.com`. Events sent to the wrong region are dropped silently.
- Leave PostHog consent gating alone unless asked. It's backlog on purpose.
