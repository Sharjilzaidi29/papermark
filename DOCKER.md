# Production Docker Build & Runtime Guide

## Architecture Overview
- *Stage 1 (deps)*: Installs full dependencies (npm ci) and generates the Prisma Client on node:24-slim.
- *Stage 2 (builder)*: Compiles the Next.js production bundle with build-time NEXT_PUBLIC_* placeholders, prunes devDependencies (npm prune --omit=dev), and explicitly retains prisma@6.5.0 CLI so runtime container startup can execute prisma migrate deploy.
- *Stage 3 (runner)*: Minimal production image running as non-root user nextjs (UID 1001) with entrypoint.sh and HEALTHCHECK.

## Startup Flow (entrypoint.sh)
1. Scans /app/.next (*.js, *.html, *.json) and replaces build-time NEXT_PUBLIC_* placeholders with runtime environment values.
2. Runs ./node_modules/.bin/prisma migrate deploy when POSTGRES_PRISMA_URL is provided, ensuring all database migrations apply *before* Next.js accepts traffic.
3. Executes npm run start via exec "$@".

## Explicit OSS Module Aliases (next.config.mjs)
Because this open-source checkout omits private Enterprise Edition (@/ee/*) directories and proprietary email templates, next.config.mjs explicitly aliases only the 52 missing modules referenced in the codebase to ee-stub.js (no wildcard scanning):
- **Branding & Custom Domains (@/ee/features/branding/*)**: Safe no-op/default renderers; self-hosted OSS falls back to default Papermark branding.
- **Redaction & Request Lists (@/ee/features/redaction/*, @/ee/features/request-lists/*)**: Enterprise-only UI dialogs/sheets that safely render nothing when disabled on OSS plans.
- **Billing, Limits & Referrals (@/ee/stripe/*, @/ee/limits/*, @/ee/features/billing/*, @/ee/features/partners/*)**: SaaS subscription/trial gates that default to falsy/permissive self-hosted checks.
- **Conversations, Conversions & Permissions (@/ee/features/conversations/*, @/ee/features/conversions/*, @/ee/features/permissions/*, @/ee/features/dataroom-analytics/*)**: Enterprise add-on hooks gated behind feature flags.
- *Internal OSS Omitted Helpers (@/lib/oauth/scopes, @/lib/trigger/send-scheduled-email, @/lib/api/errors, @/lib/dataroom/apply-default-permissions, @/lib/api/auth/restricted-tokens, @react-email/components)*: Referenced in optional/SaaS-gated routes; stubbed so Webpack bundling succeeds cleanly.

### Why typescript.ignoreBuildErrors and eslint.ignoreDuringBuilds Are Enabled
Those 52 stubbed modules export dynamic runtime proxy bindings without static TypeScript .d.ts definitions. Without ignoreBuildErrors: true and ignoreDuringBuilds: true, next build fails type-checking on missing .d.ts signatures for proprietary @/ee/* imports even though the compiled JavaScript executes safely at runtime.

## Migration Trigger Environment Variable
- *POSTGRES_PRISMA_URL* (along with POSTGRES_PRISMA_URL_NON_POOLING for direct schema connections): When POSTGRES_PRISMA_URL is set at container startup, entrypoint.sh runs ./node_modules/.bin/prisma migrate deploy before starting Next.js. When unset, migrations are skipped cleanly.

## TypeScript & ESLint Justification (npx tsc --noEmit)
Running npx tsc --noEmit on the clean upstream OSS checkout produces pre-existing errors caused by omitted @/ee/* Enterprise modules and proprietary billing/plan types (e.g. TS2307: Cannot find module '@/ee/stripe/currency', TS2551: Property 'amountUsd' does not exist). Because modifying upstream application business logic is out of scope for containerization, typescript.ignoreBuildErrors: true and eslint.ignoreDuringBuilds: true are retained in next.config.mjs.
