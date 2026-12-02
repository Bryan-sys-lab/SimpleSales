# SimpleSales security operations runbook

## What this covers

This runbook covers account and staff authentication events, device access,
the admin Security feed, and security-alert email delivery for the Cloudflare
Worker.

Server-generated audit entries are authoritative. Entries prefixed
`client_reported_` come from an app device and are unverified reports; use their
device-reported time as context only. Email contains summary counts, not the
underlying identity, network, or device details.

## Before relying on the controls

1. Apply D1 migrations in timestamp order to the target environment:
   - `20261202090000_security_alert_delivery_state`
   - `20261202094500_security_rate_limit_state`
   - `20261202103000_access_token_revocation`
2. Deploy the Worker only after both migrations succeed. Shared authentication
   throttles fail closed if their D1 state cannot be read or written.
3. Confirm the production and staging `EMAIL` bindings and
   `CLOUDFLARE_EMAIL_FROM` configuration.
4. Confirm `SECURITY_ALERT_EMAIL` is the monitored security mailbox.
5. In staging, cause a controlled failed login and verify:
   - the authoritative event appears in the admin Security feed;
   - a high-risk alert arrives within the configured cooldown; and
   - repeated attempts receive HTTP 429 with `Retry-After`.
6. Confirm a client-reported offline event appears as unverified, and verify
   that a failed upload retries after a later successful staff login.

Do not treat the control as operational until the migration and delivery checks
above have succeeded. Neither migration nor production deployment is performed
by this runbook or by the code change itself.

## Request and live-session protections

- Configure `ADMIN_BACKEND_URL` as an HTTPS origin in production. Plain HTTP is
  accepted only for localhost during development; paths, credentials, query
  strings, and fragments are rejected before the admin proxy forwards a
  session token.
- Keep `FRONTEND_URL` and `ADMIN_APP_ORIGIN` aligned with the exact trusted
  browser origins. Browser WebSocket handshakes with other origins are rejected;
  the tenant live channel additionally checks that the bearer-token subject has
  an active profile in the requested tenant.
- Admin live tickets are short-lived and one-use. The browser sends the ticket
  as the first WebSocket message over the encrypted connection, never in the
  URL or subprotocol. Pending admin connections close after five seconds and
  are capped per live hub.
- Authentication responses and admin proxy responses use `Cache-Control:
  no-store`. The admin app sets clickjacking, MIME-sniffing, referrer, feature,
  and cross-origin boundary headers. Production HSTS is one year for the admin
  host; `includeSubDomains` and preload are intentionally omitted.
- Admin logout is forwarded to the backend and revokes the active JWT before
  the HttpOnly cookie is cleared. Owner logout also revokes the access token
  used for the logout request. Expired revocation records are pruned by the
  daily Worker schedule. The D1 migration must be applied before deploying
  this change; protected requests fail closed if revocation state is
  unavailable.
- Strict CSP is intentionally not enforced until inline-script dependencies
  and a reporting endpoint have been audited; do not treat the other headers as
  a substitute for that review.

## Alert cadence and limits

- Routine auth-audit digest: every 15 minutes when there are new records.
- High-risk alert: checked by the one-minute scheduled Worker, with a maximum
  of one urgent email per 15 minutes; events during the cooldown are bundled.
- The email provider may deliver at least once. If a scheduled invocation
  succeeds in sending but fails before saving its cursor, a repeated summary is
  possible.
- Each email is capped at 500 events. The email notes when more records remain
  for a later notification.
- Shared authentication throttles use fixed windows and D1 atomic counters for
  account- and client-IP-based limits.
- Current thresholds include staff sign-in at 10 attempts per tenant/username
  per minute and 60 per tenant/IP per minute; admin sign-in at 8 per
  account/IP and 60 per IP per 15 minutes; and owner credential checks at 20
  per account/IP and 100 per IP per 10 minutes. Email-code actions are capped
  at 30 requests per IP per hour in addition to per-mailbox limits.
  Their identifying input is HMACed with the auth signing secret; raw email,
  username, and IP values are not stored in the rate-limit table.
- `AUTH_JWT_SECRET` and any `AUTH_JWT_SECRET_PREVIOUS` must each contain at
  least 32 cryptographically random bytes. Weak configuration prevents Worker
  startup/authentication; rotate a weak key through the documented overlap
  process rather than placing raw key material in source control.
- Staff PIN verification rejects PBKDF2 hashes below the current 100,000
  iteration floor; older valid hashes are upgraded after successful
  verification. Keep client/server parameters aligned and benchmark Cloudflare
  Worker CPU before raising the target work factor.
- New access tokens last 15 minutes; owner refresh tokens rotate with a
  30-day inactivity expiry. Remembered admin tokens and staff sessions last
  seven days. Previously issued longer JWTs remain valid only until their
  original signed expiry to avoid forcing a simultaneous logout.

## Triage

1. Open the admin Security page from the alert link and review the event type,
   server timestamp, outcome, and source.
2. Treat client-reported records as leads, not proof. Correlate with server
   authentication events and device authorization history.
3. Preserve the alert, relevant event timestamps, request IDs, and a concise
   incident timeline in the approved incident record. Do not copy PINs,
   bearer tokens, refresh tokens, or full request/response bodies into notes.
4. If the event is not understood, verify the affected tenant and device with
   an authorized operator through a separate trusted channel before changing
   access.

## Containment and recovery

1. For a suspected compromised till, revoke its device authorization in the
   admin console. Verify that the device can no longer obtain a staff session
   or offline lease.
2. For a suspected staff credential compromise, disable or reset the staff
   credential using the supported owner workflow, then verify online login
   behavior. Do not re-enable a device until its owner confirms possession.
3. For an administrator compromise, revoke the affected admin account/session,
   rotate the relevant credential through the approved admin process, and
   review subsequent account, PIN, and device changes.
4. Confirm containment through a fresh server-side request and the Security
   feed. A client-reported event alone does not confirm that access was revoked.
5. Restore only the minimum access required, then document the action, operator,
   time, and verification evidence.

## Delivery or migration failure

- If auth endpoints return errors after a rollout, inspect Worker logs for
  `security_rate_limit_state`, `access_token_revocation`, or D1 binding errors.
  Do not disable shared throttling or token-revocation checks as a workaround;
  apply/repair the migration, then retry.
- If an alert is missing, check the scheduled Worker invocation, D1 delivery
  state, Email Sending binding, sender configuration, and recipient mailbox.
  Failed sends should not advance the delivery cursor.
- If the admin Security feed is unavailable, preserve alert emails and use the
  approved backend on-call process to inspect `auth_audit_events`.

## Known compatibility limitations

- Existing 4-digit staff PINs remain supported during the migration period.
  Enforce a six-digit-only policy only after the app/backend compatibility plan
  and forced-reset path are ready.
- Client-reported timestamps and event types are not cryptographically
  authoritative.
- The D1 migrations and email delivery must be verified in staging before
  production; code changes alone do not enable these controls in a deployed
  environment.
