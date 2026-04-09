# ─── Stage 1: Dependency installer ───────────────────────────────────────────
FROM node:20-alpine AS deps

WORKDIR /app

# Copy manifests only — lets Docker cache this layer unless deps change
COPY package.json package-lock.json* ./

RUN npm ci --omit=dev

# ─── Stage 2: Production image ────────────────────────────────────────────────
FROM node:20-alpine AS runner

# Security: run as non-root
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

WORKDIR /app

# Copy pruned node_modules from deps stage
COPY --from=deps /app/node_modules ./node_modules

# Copy application source
COPY index.js ./

# Set ownership
RUN chown -R appuser:appgroup /app

USER appuser

# Expose the app port (App Service will override via PORT env var)
EXPOSE 3000

# Health-check so Azure/Kubernetes can detect readiness quickly
HEALTHCHECK --interval=15s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1

CMD ["node", "index.js"]
