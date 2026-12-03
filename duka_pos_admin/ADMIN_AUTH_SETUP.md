# Admin authentication and operations setup

## Required environment

Configure the **backend Worker** with a private `SYSTEM_ADMIN_TOKEN` secret and an `AUTH_JWT_SECRET` containing at least 32 cryptographically random bytes. If rotating the JWT secret, configure `AUTH_JWT_SECRET_PREVIOUS` with the previous strong key during the overlap period, then remove it after existing tokens have expired. Set `SYSTEM_ADMIN_EMAIL=brian@nerva.co.ke` and `ADMIN_APP_ORIGIN=https://simpleranalytics.nerva.co.ke` as backend Worker variables. Configure the admin Worker with server-only `ADMIN_BACKEND_URL` pointing at the backend origin.

For production, generate a high-entropy token locally and place it in a temporary,
access-restricted JSON file with the `SYSTEM_ADMIN_TOKEN` property. From the
backend project directory, pass that file to the guarded promotion script:

```powershell
.\scripts\deploy-cloudflare.ps1 -PromoteProduction -SystemAdminTokenFile <path-to-protected-json>
```

The script uploads the token with the final backend deployment, after staging
journeys, production migration, and schema checks pass. This avoids the immediate
deployment that `wrangler secret put` would otherwise trigger. Do not put the
token in the admin Worker, a `NEXT_PUBLIC_` variable, source control, or a browser
setting. The super-admin email is fixed by `SYSTEM_ADMIN_EMAIL`; the first
administrator signs in with that email and the backend secret.

Department admin accounts are created from **Admin access** with an email address and a required six-digit app password/PIN. The credential is stored as the same bcrypt hash on the ordinary app user account used by `/auth/login`, never returned by the backend, and shown once in the creating browser so it can be shared separately from the email address. If that email already has an app account, setup replaces that account's password. Admin authorization and permissions remain in the administrator access record. Department admins sign in through the app's normal email/password flow with the `admin` audience; the backend issues an admin-scoped session only when exactly one active administrator access record exists for that user. The normal user lockout counters apply. Existing department accounts must have an app password set or reset from **Admin access** before signing in; department keys are no longer accepted. Delegated managers can only create accounts in their department, choose lower roles, and grant permissions and capabilities they already hold.

The system administrator continues to use the private `SYSTEM_ADMIN_TOKEN` as a break-glass credential. It is not a department-admin login method and must never be shared with department admins.

## Database and deployment

Apply backend Prisma migrations before enabling the new admin screens, then deploy the backend and admin Workers. `SYSTEM_ADMIN_TOKEN` and `AUTH_JWT_SECRET` are Worker secrets and must be set separately in each environment. Keep `ADMIN_BACKEND_URL` on HTTPS outside local development.

For the admin Worker GitHub Actions deployment, configure the repository secret
`CLOUDFLARE_ADMIN_API_TOKEN` in **SimpleSales → Settings → Secrets and variables
→ Actions**. Use a Cloudflare API token with **Workers Editor** access scoped to
the `analytics` Worker. The existing `CLOUDFLARE_ACCOUNT_ID` Actions variable
identifies the account. This deploy token is not a Worker runtime secret and is
separate from the backend CI token. Replace the placeholder secret value before
rerunning the deployment workflow.

The department admin session is an HttpOnly, Secure, SameSite cookie with a 15-minute lifetime (or seven days when explicitly remembered). Browser requests use the same-origin admin proxy; the proxy forwards the bearer token server-side. The system administrator continues to use the private `SYSTEM_ADMIN_TOKEN` only for break-glass access.
