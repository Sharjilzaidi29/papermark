# Stage 1: Install dependencies & generate Prisma Client
FROM node:24-slim AS deps
WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends openssl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json ./
COPY prisma ./prisma
RUN npm ci

# Stage 2: Build the Next.js production bundle
FROM node:24-slim AS builder
WORKDIR /app

ENV NEXT_TELEMETRY_DISABLED=1
ENV NODE_ENV=production
ENV NODE_OPTIONS="--max-old-space-size=2048"
ENV NEXT_PUBLIC_BASE_URL=NEXT_PUBLIC_BASE_URL
ENV NEXT_PUBLIC_APP_BASE_HOST=NEXT_PUBLIC_APP_BASE_HOST
ENV NEXT_PUBLIC_WEBHOOK_BASE_HOST=NEXT_PUBLIC_WEBHOOK_BASE_HOST
ENV NEXT_PUBLIC_MARKETING_URL=NEXT_PUBLIC_MARKETING_URL
ENV NEXT_PUBLIC_DOCS_URL=NEXT_PUBLIC_DOCS_URL
ENV NEXT_PUBLIC_HANKO_TENANT_ID=NEXT_PUBLIC_HANKO_TENANT_ID

COPY --from=deps /app/node_modules ./node_modules
COPY . .

RUN DATABASE_URL="postgresql://placeholder:placeholder@localhost:5432/placeholder" \
    DIRECT_URL="postgresql://placeholder:placeholder@localhost:5432/placeholder" \
    POSTGRES_PRISMA_URL="postgresql://placeholder:placeholder@localhost:5432/placeholder" \
    POSTGRES_PRISMA_URL_NON_POOLING="postgresql://placeholder:placeholder@localhost:5432/placeholder" \
    NEXTAUTH_SECRET="build-placeholder" \
    NEXTAUTH_URL="http://localhost:3000" \
    HANKO_API_KEY="build-placeholder" \
    OPENAI_API_KEY="sk-build-placeholder" \
    RESEND_API_KEY="re_build_placeholder" \
    STRIPE_SECRET_KEY="sk_test_build_placeholder" \
    STRIPE_WEBHOOK_SECRET="whsec_build_placeholder" \
    SLACK_CLIENT_ID="build-placeholder" \
    SLACK_CLIENT_SECRET="build-placeholder" \
    npm run build && \
    npm prune --omit=dev && \
    npm install --no-save prisma@6.5.0 && \
    rm -rf .next/cache /root/.npm

# Stage 3: Minimal non-root production runtime
FROM node:24-slim AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

RUN apt-get update && apt-get install -y --no-install-recommends openssl ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd --system --gid 1001 nodejs \
    && useradd --system --uid 1001 --gid nodejs nextjs

COPY --from=builder --chown=nextjs:nodejs /app/package.json ./package.json
COPY --from=builder --chown=nextjs:nodejs /app/next.config.mjs ./next.config.mjs
COPY --from=builder --chown=nextjs:nodejs /app/ee-stub.js ./ee-stub.js
COPY --from=builder --chown=nextjs:nodejs /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next ./.next
COPY --from=builder --chown=nextjs:nodejs /app/node_modules ./node_modules
COPY --from=builder --chown=nextjs:nodejs /app/prisma ./prisma
COPY --chown=nextjs:nodejs entrypoint.sh ./entrypoint.sh
RUN chmod +x ./entrypoint.sh

USER nextjs

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
  CMD curl -f http://localhost:3000/api/health || exit 1

ENTRYPOINT ["./entrypoint.sh"]
CMD ["npm", "run", "start"]
