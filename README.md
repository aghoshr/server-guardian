# Server Guardian — Automated Linux Health Monitor & Self-Healing Daemon

A modular Bash monitoring and self-healing daemon built for Linux servers to track system health, detect SSH brute-force attempts, automatically remediate service failures, and dispatch real-time JSON webhook alerts.

## Key Features
- **Resource Monitoring:** Tracks CPU, RAM, and root disk (`/`) utilization against externalized thresholds (`config/thresholds.conf`).
- **Self-Healing Service Recovery:** Detects stopped system services via `systemctl`, triggers automated restarts, and verifies post-recovery state.
- **Security Log Auditing:** Parses `/var/log/auth.log` using `grep` and `awk` to detect failed SSH login spikes and identify top offending IP addresses.
- **Webhook Alerting & Scheduling:** Sends structured JSON alerts via `curl` on critical events and runs automatically every 5 minutes via `cron`.

## Usage
```bash
chmod +x scripts/server_guardian.sh
./scripts/server_guardian.sh
```
