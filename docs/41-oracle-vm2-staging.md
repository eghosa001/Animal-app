# Animal Platform — Oracle Cloud VM 2 staging runbook

Status: deployment files prepared; **not yet installed on the Oracle VM**. The first Oracle instance (`CCA-ORACLE`) runs CaneCorsoAncestry and **must never be modified** for Animal Platform.

## Required target and safety boundary

Deploy exclusively to the **second OCI ARM64 instance** currently hosting OpenCode. Before changing anything, verify in OCI Console that the instance is the intended second VM and identify its OCID, public IP, operating system, free disk and memory. Never infer that the first Oracle instance is the target based on the user's OCI account.

Do not run the cleanup on the first instance. The first instance's historic public IP is documented privately elsewhere; it is intentionally omitted from this repository. Do not use the first instance's SSH key or GitHub Actions runner for this deployment. The first instance hosts unrelated production services.

## Target architecture

- Oracle VM.Standard.A1.Flex, ARM64; for the user's small second VM a 1 OCPU / ~6 GB RAM allocation can run a **staging** web process, Postgres 17, Redis 7 and TLS proxy at modest request volume. This is **not** a production availability or capacity guarantee.
- Docker Compose with isolated network for database/cache. Exposed ports: 80 and 443 at the host **only**; SSH is restricted to the operator's IP. Never expose PostgreSQL 5432, Redis 6379 or Django 8000.
- Django ASGI + Uvicorn, PostgreSQL persistent volume, Redis persistent volume, Caddy HTTPS, admin MFA, backups with restic to an independent object-store account.
- Private S3-compatible object storage (two distinct buckets) for listing images and sensitive evidence. Cloudflare Stream is optional for private creator video uploads, and both Stream publication/upload gates remain disabled until the provider and moderation flow are ready.
- Staging records are synthetic and no live payment integration exists.

## Safe migration of the second machine from OpenCode

1. Verify you have SSH access to the **SECOND** instance; take a snapshot/boot-volume backup if required.
2. Record installed software, services, ports and running workloads:

   ```sh
   hostnamectl
   uname -m
   free -h
   df -h
   sudo systemctl list-unit-files --type=service | grep -Ei 'opencode|open-code' || true
   sudo systemctl list-units --all --type=service | grep -Ei 'opencode|open-code' || true
   pgrep -af 'opencode|open-code' || true
   sudo ss -lntup
   ```

3. If and only if the relevant process belongs to the second VM's OpenCode installation, stop and disable the **specific identified OpenCode service**. Preserve unrelated services, application files, provider credentials and directories; do not run broad killall, rm -rf, user deletion, Docker prune, or wipe.
4. Uninstall only the verified OpenCode package using its original installation method. Do not erase the user's OpenCode API credentials; back up or revoke them according to the user's preference. Never print or commit any credentials.

No remote cleanup script should run without verifying the target instance identity and running-service list first.

## Oracle Linux 9 host setup (only SECOND VM)

The host may use another image; verify `/etc/os-release` first. If Oracle Linux 9, the official Docker Engine RHEL9 installation procedure is compatible with ARM64 where Docker supplies the relevant architecture packages. Confirm the currently supported install method at https://docs.docker.com/engine/install/rhel/ before applying it.

Install Docker Engine, Compose V2 plugin, git and restic through vendor-supported repositories; enable Docker service, and add only the dedicated deploy operator to the necessary permissions. Do not put other applications in the Docker group; membership is equivalent to root.

Check the OCI subnet security rules and host firewall: allow incoming 80/443 only if direct public Caddy HTTPS is used and restrict SSH to the operator IP. This is **not** needed if configuring a separately verified private Cloudflare Tunnel instead of Caddy; do not open unneeded network ports.

## Deploy configuration

Clone the repository to an isolated directory, for example `/opt/anima/Animal-app` under an appropriately restricted deployment user.

```sh
cd /opt/anima/Animal-app
cp infrastructure/vps/env.example infrastructure/vps/.env
chmod 600 infrastructure/vps/.env
openssl rand -hex 32
openssl rand -hex 32
# Fill the env file with two DIFFERENT generated secrets; never post them in chat.
python3 scripts/check_vps_env.py infrastructure/vps/.env
docker compose --env-file infrastructure/vps/.env -f infrastructure/vps/compose.yaml config --quiet
docker compose --env-file infrastructure/vps/.env -f infrastructure/vps/compose.yaml up -d --build
docker compose --env-file infrastructure/vps/.env -f infrastructure/vps/compose.yaml ps
curl -fsS https://YOUR_CONFIGURED_HOSTNAME/health/live
curl -fsS https://YOUR_CONFIGURED_HOSTNAME/health/ready
```

Set `ANIMA_DOMAIN` to a DNS name you control and configure its A/AAAA record; configure Caddy only once DNS resolves and the OCI firewall allows HTTPS. The app's strict production-mode security checks require `DJANGO_SECRET_KEY`, a Postgres URL and shared Redis, all wired by the Compose stack.

Private photo and seller-evidence uploads stay unavailable until private bucket credentials exist. Verification email stays unavailable until real SMTP credentials exist. Never enable `ANIMA_DEMO_MODE` on a public server.

## Backups and restoration

The PostgreSQL Docker volume alone is **not a backup**. Create a second private `infrastructure/vps/backup.env` (mode 0600) with a remote restic repository, `RESTIC_PASSWORD_FILE` referencing a protected password file, and any needed object-store auth variables. Run `bash scripts/backup_vps.sh` after setting it up; initialize the restic repository with `restic init` if it is new. Schedule this on the host with a monitored daily systemd timer, and test recovery into a separate scratch database. Keep Caddy ACME certificates and private media metadata backed up separately. Preserve the legal/data-retention requirements for evidence files.

Do not claim production readiness without at least one successful restore, uptime alerts, an incident plan and actual load tests.

## Mobile integration

The Android debug demo build still uses locally bundled public preview clips, not the staging backend. A separately compiled **staging** mobile build must use `--dart-define=API_BASE_URL=https://YOUR_CONFIGURED_HOSTNAME` and must not enable `ANIMA_DEMO_MODE`; never substitute `127.0.0.1` (the device itself).

## Deployment status checklist

- [x] Dedicated portable ARM64-capable source stack in GitHub
- [x] Production-mode Django defaults and no exposed DB/cache ports
- [x] Local credential validation, health checks, encrypted backup script
- [ ] Second instance independently identified and access verified
- [ ] OpenCode selectively stopped and removed from **second instance only**
- [ ] DNS, private media storage and SMTP provisioned
- [ ] Docker + stack installed on the second instance
- [ ] Staging TLS and `/health/ready` confirmed remotely
- [ ] Daily encrypted offsite backup and restore tested
- [ ] Mobile API staging build pointed at the verified hostname
