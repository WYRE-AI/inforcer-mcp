# Multi-stage build for efficient container size
FROM node:26-alpine AS builder

# Build arguments
ARG VERSION="unknown"
ARG COMMIT_SHA="unknown"
ARG BUILD_DATE="unknown"
ARG NODE_AUTH_TOKEN

# Set working directory
WORKDIR /app

# git is required to fetch the node-inforcer SDK from its public git tag
RUN apk add --no-cache git

# Copy package files and .npmrc (retained for any future GitHub Packages deps)
COPY package*.json .npmrc ./

# Copy source before install. The SDK is a git dependency whose own 'prepare'
# script builds it from source, so install scripts must run -- and the root
# 'prepare' needs the source tree already present when they do.
COPY . .

# Install dependencies (this also builds the SDK) and then the application
RUN npm ci

# Build the application
RUN npm run build

# Prune dev dependencies in builder stage (while .npmrc auth is still available)
RUN npm prune --omit=dev

# Remove .npmrc so auth token is not leaked into production image
RUN rm -f .npmrc

# Production stage
FROM node:26-alpine AS production

# Pull patched busybox (1.38.0-r13+) for CVE-2026-124747, CVE-2026-38753,
# CVE-2026-38755 and CVE-2025-60876; the node:26-alpine base still ships 1.38.0-r9
RUN apk upgrade --no-cache busybox busybox-binsh

# Create a non-root user for security
RUN addgroup -g 1001 -S inforcer && \
    adduser -S inforcer -u 1001 -G inforcer

# Set working directory
WORKDIR /app

# Copy package files and built application from builder stage
COPY --from=builder /app/package.json ./
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/node_modules ./node_modules

# Create logs directory
RUN mkdir -p /app/logs && chown -R inforcer:inforcer /app

# Switch to non-root user
# The runtime only executes node; drop the bundled npm CLI (and its CVE-prone deps)
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx

USER inforcer

# Expose port
EXPOSE 8080

# Health check against the actual HTTP endpoint
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:8080/health || exit 1

# Set environment variables.
# 0.0.0.0 is the interface inside the container. Startup still refuses to run
# without a real CONDUIT_S2S_SECRET. MCP_ALLOW_INSECURE_DEV=1 forces 127.0.0.1
# even while this host is 0.0.0.0. Gateway mode reads Inforcer credentials from
# X-Inforcer-Region and X-Inforcer-API-Key only.
ENV NODE_ENV=production
ENV LOG_LEVEL=info
ENV MCP_TRANSPORT=http
ENV MCP_HTTP_PORT=8080
ENV MCP_HTTP_HOST=0.0.0.0
ENV AUTH_MODE=gateway

# Define volume for logs
VOLUME ["/app/logs"]

# Start the application
CMD ["node", "dist/http.js"]

# Build arguments for runtime
ARG VERSION="unknown"
ARG COMMIT_SHA="unknown"
ARG BUILD_DATE="unknown"

# Labels for metadata
LABEL io.modelcontextprotocol.server.name="io.github.WYRE-AI/inforcer-mcp"
LABEL maintainer="engineering@wyre.ai"
LABEL version="${VERSION}"
LABEL description="Inforcer MCP Server - Model Context Protocol server for the Inforcer M365 baseline governance platform"
LABEL org.opencontainers.image.title="inforcer-mcp"
LABEL org.opencontainers.image.description="Model Context Protocol server for Inforcer M365 baseline governance integration"
LABEL org.opencontainers.image.version="${VERSION}"
LABEL org.opencontainers.image.created="${BUILD_DATE}"
LABEL org.opencontainers.image.revision="${COMMIT_SHA}"
LABEL org.opencontainers.image.source="https://github.com/WYRE-AI/inforcer-mcp"
LABEL org.opencontainers.image.documentation="https://github.com/WYRE-AI/inforcer-mcp/blob/main/README.md"
LABEL org.opencontainers.image.url="https://github.com/WYRE-AI/inforcer-mcp/pkgs/container/inforcer-mcp"
LABEL org.opencontainers.image.vendor="Wyre Technology"
LABEL org.opencontainers.image.licenses="Apache-2.0"
