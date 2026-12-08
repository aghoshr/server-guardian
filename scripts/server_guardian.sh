#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_FILE="$BASE_DIR/config/thresholds.conf"
LOG_FILE="$BASE_DIR/logs/guardian.log"

source "$CONFIG_FILE"

send_webhook_alert() {
    local level="$1"
    local message="$2"

    if [ -n "$WEBHOOK_URL" ]; then
        curl -s -X POST -H "Content-Type: application/json" \
            -d "{\"text\": \"[$level] Server Guardian: $message\"}" \
            "$WEBHOOK_URL" > /dev/null || true
    fi
}

log_message() {
    local level="$1"
    local message="$2"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$level] $message" | tee -a "$LOG_FILE"

    if [[ "$level" == "ALERT" || "$level" == "CRITICAL" || "$level" == "SECURITY_ALERT" || "$level" == "RECOVERED" ]]; then
        send_webhook_alert "$level" "$message"
    fi
}


check_cpu() {
    local cpu_usage
    cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print 100 - $8}' | cut -d'.' -f1)
    if [ "$cpu_usage" -ge "$CPU_THRESHOLD" ]; then
        log_message "ALERT" "High CPU: ${cpu_usage}% (Limit: ${CPU_THRESHOLD}%)"
    else
        log_message "OK" "CPU is healthy: ${cpu_usage}%"
    fi
}



# 3 self-healing service check----------------

check_and_heal_service() {
    if systemctl is-active --quiet "$SERVICE_NAME"; then
        log_message "OK" "Service '$SERVICE_NAME' is running normally."
    else
        log_message "WARN" "Service '$SERVICE_NAME' is DOWN! Attempting self-heal restart..."
        sudo systemctl restart "$SERVICE_NAME"
        sleep 2
        if systemctl is-active --quiet "$SERVICE_NAME"; then
            log_message "RECOVERED" "Service '$SERVICE_NAME' restarted successfully."
        else
            log_message "CRITICAL" "Failed to recover service '$SERVICE_NAME'! Manual intervention needed."
        fi
    fi
}



# ---------------------------------------------------
# 4 Log parscing & security audits
# ---------------------------------------------------

check_failed_logins() {
    if [ ! -f "$AUTH_LOG_FILE" ]; then
        log_message "INFO" "Auth log not found at $AUTH_LOG_FILE, skipping SSH audit."
        return
    fi

    local failed_count
    failed_count=$(grep -c "Failed password" "$AUTH_LOG_FILE" || true)

    if [ "$failed_count" -ge "$FAILED_LOGIN_LIMIT" ]; then
        local top_ip
        top_ip=$(grep "Failed password" "$AUTH_LOG_FILE" | awk '{print $(NF-3)}' | sort | uniq -c | sort -nr | head -n 1)
        log_message "SECURITY_ALERT" "Detected $failed_count failed SSH logins! Top offender (count IP): $top_ip"
    else
        log_message "OK" "SSH login attempts normal ($failed_count failed attempts)."
    fi
}



# ----------------------------------------------------

log_message "INFO" "Starting Server Guardian..."


check_ram() {
    local ram_usage
    ram_usage=$(free | awk '/Mem:/ {printf("%.0f", $3/$2 * 100)}')
    if [ "$ram_usage" -ge "$RAM_THRESHOLD" ]; then
        log_message "ALERT" "High RAM: ${ram_usage}% (Limit: ${RAM_THRESHOLD}%)"
    else
        log_message "OK" "RAM is healthy: ${ram_usage}%"
    fi
}

check_disk() {
    local disk_usage
    disk_usage=$(df -h / | awk 'NR==2 {print $5}' | tr -d '%')
    if [ "$disk_usage" -ge "$DISK_THRESHOLD" ]; then
        log_message "ALERT" "High Disk on /: ${disk_usage}% (Limit: ${DISK_THRESHOLD}%)"
    else
        log_message "OK" "Disk on / is healthy: ${disk_usage}%"
    fi
}

# function calls----------------------

check_cpu
check_ram
check_disk
check_and_heal_service
check_failed_logins
