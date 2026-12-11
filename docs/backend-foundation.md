# Throne of Grace Ministry TV — backend foundation

This branch contains an initial Supabase/Postgres schema proposal only. It is not deployed and has not been applied to a database.

## Included
- Auth-linked profiles and role helper (owner, admin, editor, staff, member).
- Private prayer requests with team workflow.
- Testimony review and explicit publication consent.
- Sermon and event publishing records.
- Newsletter consent records.
- Social connection metadata and content workflow for YouTube, Facebook, Instagram, TikTok, LinkedIn, X, and WhatsApp.

## Security decisions
- Row Level Security is enabled on every application table.
- Anonymous visitors do not receive direct write access to prayer requests, testimonies, or newsletter records. Add validated server-side Edge Functions for public submission.
- Prayer requests are private by default. Team access is role-limited.
- Testimonies are publicly readable only after publication and recorded consent.
- Social OAuth tokens must be stored in a server-side secret store (for example Supabase Vault); the database stores only a secret reference.
- Never put Supabase secret/service-role keys or social tokens in browser code or commit them to Git.

## Before deployment
1. Confirm the ministry owner and authorised administrators.
2. Create a dedicated Supabase project only after explicit approval.
3. Review the SQL with the owner and test RLS using separate member/editor/admin accounts.
4. Add validated Edge Functions for anonymous prayer requests, testimony submissions, newsletter opt-ins, and social provider callbacks.
5. Configure official provider OAuth apps and scopes only after account-owner approval. API access and publishing features depend on each platform's approval and account type.
6. Add backups, retention rules, privacy wording, consent capture, abuse prevention, and monitoring.
7. Deploy only after a reviewed pull request and separate deployment approval.

No cloud resources, accounts, credentials, or live website files are changed by this branch.
