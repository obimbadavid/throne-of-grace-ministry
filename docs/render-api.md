# Render API service — Throne of Grace Ministry TV

## Runtime
- Node.js 20+
- Build command: `npm install`
- Start command: `npm start`
- Health check path: `/healthz`
- Readiness path: `/readyz`

## Environment
Set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `FRONTEND_ORIGINS` in the Render service environment. Use the project's publishable/anon key only. Do not use a service-role key in this API.

## Routes
- `GET /healthz` — process liveness.
- `GET /readyz` — confirms required Supabase settings exist.
- `GET /api/v1/auth/me` — validates a Supabase bearer access token and returns minimal user identity.
- `GET /api/v1/public/sermons` — published sermons only.
- `GET /api/v1/public/events` — published events only.
- `GET /api/v1/public/testimonies` — published testimonies with explicit publication consent only.

Pagination uses `limit` (1–50) and `offset` (0–10000).

## Important limits
This is a safe API foundation, not a complete ministry backend. It does not accept/store prayer requests, testimony submissions, newsletter signups, donations, social tokens, or social posts. Those need validated server-side workflows, abuse controls, owner-approved consent/privacy wording, and tested database policies before implementation. The Supabase migration in this repository is a proposal and must be reviewed and applied only to a dedicated approved project.

## Deploy manually when authorised
Create one Node web service from this repository and branch `feature/render-api-services`. Use the commands above and set the environment variables in Render. Select a no-cost plan only if currently offered and suitable; review the final price before applying. Do not attach a database here: the planned data store is a separately approved Supabase project.
