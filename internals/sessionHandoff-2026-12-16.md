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
- Data moved through the existing R2 path: freeze old API, final backup on the old VM, deploy the new VM, then `Use Backup`.
- The old production VM (`34.21.185.75`, different GCP account) has its stack stopped and backup timers disabled. Deleting it is left to the account owner.
- `deploy/scripts/assert-ready-cloud.sh` accepts an optional expected release SHA, retries (12 x 5s by default), and is wired into Deploy Production, Deploy Staging, and Use Backup. Smoke now fails if DNS still serves another VM's release.
- `internals/deploymentGuide.md` section 6.3 is the canonical VM migration runbook.

## Operational Notes

- Never leave a retired production VM with its backup timers enabled. Its stale daily backups would become the newest R2 objects.
- The new VM's first daily backup runs at 02:00 Asia/Jakarta after the deploy installed the timers. Confirm a `daily` object for the new host appears in R2 the next morning.

## Recommended Next Start

1. Confirm the first daily R2 backup from the new VM succeeded.
2. Delete the old VM (`34.21.185.75`) from the other GCP account once the new VM has been stable for a few days.
