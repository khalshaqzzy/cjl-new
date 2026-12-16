# Session Handoff 2026-12-16

Document status: Active
Created: 2026-12-16
Purpose: repo and infrastructure snapshot after migrating production to a new GCP VM

## Current State

- Production now runs on GCP `cjl-production` in project `project-b2cd3028-e7a0-463a-b8a`, zone `asia-southeast2-a`:
  - `e2-standard-2` (2 vCPU, 8 GB RAM), 100 GB `pd-ssd`, Ubuntu 24.04 LTS, deletion protection on
  - static IP `cjl-production-ip` = `34.101.100.253`
  - firewall rule `cjl-production-allow-web` on tag `cjl-production`
  - deploy user `cjl-production-deploy` with a new key `github-actions-cjl-production-2026-12-16`
- `PRODUCTION_VM_HOST`, `PRODUCTION_VM_USER`, `PRODUCTION_VM_SSH_PORT`, `PRODUCTION_VM_SSH_PRIVATE_KEY`, and `PRODUCTION_VM_SSH_KNOWN_HOSTS` were rotated to the new VM. No secret names changed.
- Data moved through the existing R2 path (2026-12-16 UTC):
  - 01:44:47 old VM `api`, `admin-web`, and `public-web` stopped (writes frozen)
  - 01:45:04 final backup `20261216T014504Z_production_pre-deploy_cccab9f43d0605bf72340e24346b0aa8d1febc41_none.archive.gz` (404 MiB) uploaded to R2
  - old VM backup timers disabled right after
  - `Deploy Production` dispatched with `git_ref=main` (`cccab9f`, the same code that was live) to the new VM; the pre-deploy backup was skipped (0 customers)
  - `Use Backup` restored that exact archive; post-restore collection counts matched the frozen old VM (1006 customers, 10433 orders, 22035 notifications, 29386 WhatsApp messages); only `sessions` differed (TTL expiry)
- PR #7 (`ci/production-vm-migration-2026-12`) then merged to `main` and redeployed through the normal CI path.
- Dependency security upgrade in the same PR, required to pass `npm run audit:prod` against advisories published after the August release:
  - `mongodb` 6 to 7.10, `connect-mongo` 5 to 6, `zod` 3 to 4.6.7, `next` 16.3.3 to 16.5.2 (with `@next/eslint-plugin-next`), `express` ^4.22.3, `morgan` ^1.12.1, and root override `qs` 6.16.3
  - MongoDB driver 7 dropped the GridFS top-level `contentType` option. New WhatsApp media uploads store it in `metadata.contentType`, and reads fall back to the legacy top-level field for files uploaded before this release.
- The old production VM (`34.21.185.75`, different GCP account) has its stack stopped and backup timers disabled. Deleting it is left to the account owner.
- `deploy/scripts/assert-ready-cloud.sh` accepts an optional expected release SHA, retries (12 x 5s by default), and is wired into Deploy Production, Deploy Staging, and Use Backup. Smoke now fails if DNS still serves another VM's release.
- `internals/deploymentGuide.md` section 6.3 is the canonical VM migration runbook.

## Operational Notes

- Never leave a retired production VM with its backup timers enabled. Its stale daily backups would become the newest R2 objects.
- The new VM's first daily backup runs at 02:00 Asia/Jakarta after the deploy installed the timers. Confirm a `daily` object for the new host appears in R2 the next morning.

## Recommended Next Start

1. Confirm the first daily R2 backup from the new VM succeeded.
2. Delete the old VM (`34.21.185.75`) from the other GCP account once the new VM has been stable for a few days.
