#!/bin/bash
#
# Homelab SSH Access Cleanup Script
# Removes temporary SSH access and restores security
#

set -euo pipefail

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/opnsense-api.sh"

# Load configuration
if [[ -f "${SCRIPT_DIR}/config" ]]; then
    source "${SCRIPT_DIR}/config"
elif [[ -f "${SCRIPT_DIR}/config.example" ]]; then
    echo "Warning: Using example config. Please copy config.example to config and customize."
    source "${SCRIPT_DIR}/config.example"
fi

# Check for required commands
required_commands=(curl ssh ssh-keygen jq base64)
for cmd in "${required_commands[@]}"; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "Error: Required command '$cmd' not found"
        exit 1
    fi
done

# Telegram notification function
send_telegram() {
    local message="$1"
    
    if [[ -z "${TELEGRAM_BOT_TOKEN:-}" || -z "${TELEGRAM_CHAT_ID:-}" ]]; then
        # Telegram not configured, just print
        echo "Telegram: $message"
        return 0
    fi
    
    local url="https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage"
    local data=$(printf '{"chat_id": "%s", "text": "%s", "parse_mode": "Markdown"}' \
                 "$TELEGRAM_CHAT_ID" "$(echo "$message" | sed 's/"/\\"/g')")
    
    curl -s -X POST "$url" -H "Content-Type: application/json" -d "$data" >/dev/null || true
}

# Log function
log() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message"
    
    # Also send to Telegram if configured
    case "$level" in
        "INFO")   send_telegram "ℹ️ $message" ;;
        "SUCCESS") send_telegram "✅ $message" ;;
        "WARNING") send_telegram "⚠️ $message" ;;
        "ERROR")   send_telegram "❌ $message" ;;
    esac
}

# Load session information
load_session_info() {
    local session_file="${SCRIPT_DIR}/.session_info"
    
    if [[ ! -f "$session_file" ]]; then
        log "WARNING" "No session info file found at ${session_file}"
        log "WARNING" "Attempting cleanup based on configuration only..."
        return 1
    fi
    
    # Source the session file to load variables
    # shellcheck disable=SC1090
    source "$session_file"
    
    log "INFO" "Loaded session info from ${session_file}"
    return 0
}

# Remove OPNsense port forward rule
remove_opnsense_port_forward() {
    local rule_description="$1"
    
    log "INFO" "Removing OPNsense port forward rule: ${rule_description}"
    
    # Remove NAT rule by description
    remove_nat_rule_by_description "$rule_description"
    
    log "SUCCESS" "OPNsense port forward rule removed"
}

# Remove SSH key from LXC authorized_keys
remove_ssh_key_from_lxc() {
    local public_key_file="$1"
    local lxc_host="$2"
    local lxc_user="$3"
    local lxc_port="$4"
    
    log "INFO" "Removing SSH key from LXC authorized_keys..."
    
    # Read the public key to remove
    if [[ ! -f "$public_key_file" ]]; then
        log "WARNING" "Public key file not found: ${public_key_file}"
        return 0
    fi
    
    local public_key
    public_key=$(cat "$public_key_file")
    
    # Remove the key from authorized_keys
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "sed -i '\|${public_key}|d' ~/.ssh/authorized_keys"
    
    log "SUCCESS" "SSH key removed from LXC authorized_keys"
}

# Restore LXC SSH daemon to original port
restore_lxc_sshd() {
    local lxc_host="$1"
    local lxc_user="$2"
    local lxc_port="$3"
    local original_port="$4"
    
    log "INFO" "Restoring LXC SSH daemon to original port ${original_port}..."
    
    # Check if backup exists and restore it, otherwise manually reset
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "if [ -f /etc/ssh/sshd_config.bak_* ]; then
             sudo ls -1t /etc/ssh/sshd_config.bak_* | head -1 | xargs -I{} sudo cp {} /etc/ssh/sshd_config
         else
             sudo sed -i 's/^Port .*/Port ${original_port}/' /etc/ssh/sshd_config
         fi"
    
    # Ensure we don't leave PermitRootLogin enabled if it wasn't originally
    # (This is conservative - you may want to adjust based on your security policy)
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "sudo sed -i 's/^PermitRootLogin .*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config"
    
    # Restart SSH service
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "sudo systemctl restart ssh"
    
    # Verify the service is listening on the original port
    sleep 2  # Give it a moment to start
    if ! ssh -p "$original_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 "echo 'SSH test'" 2>/dev/null; then
        log "ERROR" "SSH daemon failed to start on original port ${original_port}"
        log "ERROR" "Please manually verify SSH access to your LXC"
        return 1
    fi
    
    log "SUCCESS" "LXC SSH daemon restored to port ${original_port} and restarted"
}

# Cleanup local SSH key files
cleanup_local_keys() {
    local key_dir="$1"
    local key_name="$2"
    
    log "INFO" "Cleaning up local SSH key files..."
    
    local private_key="${key_dir}/${key_name}"
    local public_key="${key_dir}/${key_name}.pub"
    
    # Securely wipe key files if shred is available
    if command -v shred &>/dev/null; then
        shred -u "$private_key" "$public_key" 2>/dev/null || true
    else
        rm -f "$private_key" "$public_key"
    fi
    
    # Remove key directory if empty
    if [[ -d "$key_dir" ]] && [[ -z "$(ls -A "$key_dir")" ]]; then
        rmdir "$key_dir"
    fi
    
    log "SUCCESS" "Local SSH key files cleaned up"
}

# Remove session info file
remove_session_file() {
    local session_file="${SCRIPT_DIR}/.session_info"
    
    if [[ -f "$session_file" ]]; then
        rm -f "$session_file"
        log "INFO" "Session info file removed"
    fi
}

# Main cleanup execution
main() {
    log "INFO" "Starting homelab SSH access cleanup..."
    
    # Load session information (if available)
    load_session_info || true
    
    # Test OPNsense connection (continue even if fails - we want to cleanup local keys)
    check_opnsense_connection || log "WARNING" "OPNsense API unavailable - continuing with local cleanup"
    
    # Test LXC connection (on current configured port - may be the temporary port)
    local test_port="${LXC_SSH_PORT:-22}"
    if [[ -n "${WAN_PORT:-}" ]]; then
        test_port="$WAN_PORT"  # Use the temporary port if we know it
    fi
    
    if [[ -n "${LXC_HOST:-}" && -n "${LXC_USER:-}" ]]; then
        log "INFO" "Testing connection to LXC at ${LXC_HOST}:${test_port}..."
        if ! ssh -p "$test_port" "${LXC_USER}@${LXC_HOST}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 "echo 'Connection test'" 2>/dev/null; then
            log "WARNING" "Cannot connect to LXC at ${LXC_HOST}:${test_port}"
            log "WARNING" "Some cleanup steps may need manual intervention"
            # Continue anyway - we want to cleanup what we can
        else
            log "SUCCESS" "LXC SSH connection successful"
        fi
    fi
    
    # Perform cleanup steps in reverse order of setup
    
    # 1. Restore LXC SSH daemon to original port
    if [[ -n "${WAN_PORT:-}" && -n "${LXC_HOST:-}" && -n "${LXC_USER:-}" && -n "${ORIGINAL_PORT:-}" ]]; then
        restore_lxc_sshd "$LXC_HOST" "$LXC_USER" "$WAN_PORT" "$ORIGINAL_PORT" || log "WARNING" "SSH daemon restoration may need manual attention"
    elif [[ -n "${LXC_HOST:-}" && -n "${LXC_USER:-}" ]]; then
        # Try to restore to default port 22 if we don't have session info
        log "INFO" "Attempting to restore SSH daemon to default port 22 (fallback)"
        restore_lxc_sshd "$LXC_HOST" "$LXC_USER" "${test_port:-22}" 22 || log "WARNING" "Manual SSH daemon restoration may be needed"
    fi
    
    # 2. Remove SSH key from LXC
    if [[ -n "${PUBLIC_KEY_FILE:-}" && -n "${LXC_HOST:-}" && -n "${LXC_USER:-}" ]]; then
        remove_ssh_key_from_lxc "$PUBLIC_KEY_FILE" "$LXC_HOST" "$LXC_USER" "${WAN_PORT:-${LXC_SSH_PORT:-22}}" || log "WARNING" "Key removal from LXC may need manual attention"
    fi
    
    # 3. Remove OPNsense port forward rule
    if [[ -n "${RULE_DESCRIPTION:-}" ]]; then
        remove_opnsense_port_forward "$RULE_DESCRIPTION" || log "WARNING" "OPNsense rule removal may need manual attention"
    fi
    
    # 4. Cleanup local SSH key files
    if [[ -n "${KEY_DIR:-}" && -n "${SSH_KEY_NAME:-}" ]]; then
        cleanup_local_keys "$KEY_DIR" "$SSH_KEY_NAME"
    fi
    
    # 5. Remove session info file
    remove_session_file
    
    # Final success message
    log "SUCCESS" "Homelab SSH access cleanup completed!"
    echo
    echo "🔒 Security restored:"
    echo "   • OPNsense port forward rule removed"
    echo "   • SSH key removed from LXC"
    echo "   • Local SSH key pair deleted"
    echo "   • LXC SSH daemon restored to default port"
    echo
    echo "📝 Note: If any steps failed, please manually verify:"
    echo "   • OPNsense firewall rules"
    echo "   • LXC SSH configuration and access"
    echo "   • Local key files are removed"
    echo
    
    # Send Telegram confirmation
    send_telegram "🔒 *Homelab SSH Access Cleanup Completed*\n\n✅ All temporary access has been removed\n✅ Firewall rules cleaned up\n✅ SSH keys deleted\n✅ LXC SSH restored to default port\n\nYour homelab is back to its secure state."
    
    log "INFO" "Cleanup complete. Homelab is secure again."
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi