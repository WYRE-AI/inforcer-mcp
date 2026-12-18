# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Security

- Upgrade busybox in the container image to 1.38.0-r13 or later (`apk upgrade --no-cache busybox busybox-binsh` in the runtime stage). This clears CVE-2026-124747 (high), CVE-2026-38753 and CVE-2026-38755 (medium), and CVE-2025-60876 (low), which the `node:26-alpine` base still ships as busybox 1.38.0-r9.
- Bump `@hono/node-server` from 1.19.x to 2.1.13 (npm override `^2.1.6`; transitive via `@modelcontextprotocol/sdk`) to clear GHSA-rmxm-3fg6-px4f (`serveStatic` double-decodes the request path) and the 2.1.6 fixes for GHSA-jpvv-r467-5p4w and GHSA-qv5m-9pm6-hqp3. Major bump: 2.x needs Node 20 or later, and the MCP HTTP transport API is unchanged. `engines.node` is raised to `>=20.0.0` to match.
- Bump vite to 8.4.3 (via lockfile refresh) to fix CVE-2026-140097 / GHSA-p4f5-76q4-ffq7 in the dev server (WYREAI-2194).
- HTTP startup refuses to run when `CONDUIT_S2S_SECRET` is empty or a known placeholder. `MCP_ALLOW_INSECURE_DEV=1` is the only bypass, and it binds `127.0.0.1` only.
- `AUTH_MODE=gateway` requires `X-Inforcer-Region` and `X-Inforcer-API-Key` on each `/mcp` request and does not fall back to `INFORCER_*` environment variables.

### Fixed

- **The HTTP transport no longer exits on a malformed request (WYREAI-741).** The request
  target was parsed against the client-supplied `Host` header, and a value that does not parse
  (or a target such as `//`) threw inside the request listener before authentication. The
  target is now parsed against a fixed base, so `Host` is no longer consulted, and a target
  that still cannot be parsed gets a `400` JSON response while the server keeps running.

- `/health` liveness endpoint no longer gates its HTTP status on credentials.
  The Azure Container Apps liveness probe calls `GET /health` with no credentials,
  so the previous credential-gated `503` caused the container to crash-loop.
  The endpoint now always returns `200`; credential presence is still reported
  in the response body (`credentials.configured`).

### Added

- Initial Inforcer MCP server wrapping the community-sourced
  `@wyre-technology/node-inforcer` SDK.
- Decision-tree navigation (`inforcer_navigate`) and an `inforcer_status`
  connectivity check (live `baselines.list()`).
- Read-only governance tools across nine domains:
  - **tenants**: `inforcer_tenants_list`, `inforcer_tenants_get`, `inforcer_tenants_resolve`
  - **baselines**: `inforcer_baselines_list`
  - **alignment**: `inforcer_alignment_scores`, `inforcer_alignment_details`
  - **policies**: `inforcer_policies_list`
  - **secure-scores**: `inforcer_secure_scores_get`
  - **identity**: `inforcer_users_list`, `inforcer_users_get`, `inforcer_groups_list`, `inforcer_groups_get`, `inforcer_roles_list`
  - **audit**: `inforcer_audit_event_types`, `inforcer_audit_search`
  - **assessments**: `inforcer_assessments_list`
  - **reports**: `inforcer_reports_types_list`, `inforcer_reports_runs_list`,
    `inforcer_reports_run_status`, `inforcer_reports_download_output`
- Two HIGH-IMPACT (non-destructive) write actions — `inforcer_assessments_run` and
  `inforcer_reports_run` — both with elicitation-based confirmation. `inforcer_reports_run`
  brings the server to cmdlet parity with the community PowerShell module's report-generation
  surface (`Invoke-InforcerReport` / `Get-InforcerReportRun` / `Save-InforcerReportOutput`),
  backed by a new `reports` resource in `@wyre-technology/node-inforcer@1.1.0`.
- Flexible tenant resolution: `tenant` arguments accept a numeric Client Tenant ID,
  a tenant DNS name, an Azure AD GUID, or a friendly name (resolved via
  `resolveTenantId`).
- Dual transport (stdio + Streamable HTTP) with gateway credential injection via
  `x-inforcer-region` / `x-inforcer-api-key` headers and cache invalidation.
- Governance prompt templates: `alignment-review`, `tenant-drift-detail`,
  `identity-posture-check`.
- Docker image, MCP Registry metadata (`server.json`), and CI workflows.

### Changed

- Release images are now signed with cosign keyless signing (Sigstore, GitHub OIDC), by digest. The release workflow pin moves to `WYRE-AI/reusable-workflows@4c8ca03`, and the caller grants `actions: read` where it was missing. See "Verifying the image" in the README.

