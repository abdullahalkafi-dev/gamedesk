# Server

Checked on 2026-12-25, read-only. Nothing was changed.

| Item | Measured |
|---|---|
| CPU | 4 virtual cores, AMD EPYC 9354P, about 99% idle |
| Memory | 15 GB total, 13 GB available |
| Disk | 193 GB total, 169 GB free |
| System | Ubuntu 24.04, Docker 29 |
| Ping | 39 ms average, 38-40 ms range, 0 of 40 packets lost |

**Verdict:** a good fit for this group. Steady ping matters more than low ping, and this one varies by only 2 ms. It was measured from one home connection, so each friend should test too.

## Shared with other services

The server also runs several websites, a game panel and a VPN. To protect them:

- All GameDesk containers together: at most 2 cores and 4 GB of memory.
- There is no swap, so memory limits are required.
- Existing containers, nginx sites and firewall rules stay as they are; we only add new ones.

## Needed before the first deploy (each needs approval)

- Two DNS records: one for the API, one for voice
- HTTPS certificates for both
- Firewall: UDP 27100-27109 (matches), UDP 7882 and TCP 7881 (voice)
- Daily backup of the database file

## Still unknown

- Memory and CPU per match server. Measured in phase 1.
