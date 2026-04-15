#!/bin/bash
#
# Homelab SSH Access Setup Script
# Creates temporary SSH access through OPNsense firewall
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
required_commands=(curl ssh ssh-keygen ssh-copy-id jq base64)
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

# Generate random port in range
generate_random_port() {
    local min="$1"
    local max="$2"
    # Use /dev/urandom for better randomness
    local port
    port=$(od -An -N2 -i /dev/urandom)
    port=$(( min + (port % (max - min + 1)) ))
    echo "$port"
}

# Check if OPNsense API is accessible
check_opnsense_connection() {
    log "INFO" "Testing OPNsense API connection..."
    if ! test_connection; then
        log "ERROR" "Cannot connect to OPNsense API at ${OPNSENSE_URL}"
        log "ERROR" "Please check:"
        log "ERROR" "  1. OPNsense URL is correct"
        log "ERROR" "  2. API key and secret are valid"
        log "ERROR" "  3. Your homelab can reach the OPNsense device"
        return 1
    fi
    log "SUCCESS" "OPNsense API connection successful"
}

# Generate SSH key pair
generate_ssh_key() {
    local key_name="$1"
    local key_bits="$2"
    local key_dir="${SCRIPT_DIR}/keys"
    
    mkdir -p "$key_dir"
    local private_key="${key_dir}/${key_name}"
    local public_key="${key_dir}/${key_name}.pub"
    
    # Remove existing keys if any
    rm -f "$private_key" "$public_key"
    
    log "INFO" "Generating ${key_bits}-bit SSH key pair..."
    ssh-keygen -t rsa -b "$key_bits" -f "$private_key" -N "" -C "homelab-temp-access-$(date +%Y%m%d%H%M%S)"
    
    log "SUCCESS" "SSH key pair generated"
    echo "$private_key" "$public_key"
}

# Add SSH key to LXC authorized_keys
add_ssh_key_to_lxc() {
    local public_key_file="$1"
    local lxc_host="$2"
    local lxc_user="$3"
    local lxc_port="$4"
    
    log "INFO" "Adding SSH key to LXC authorized_keys..."
    
    # Read the public key
    local public_key
    public_key=$(cat "$public_key_file")
    
    # Use ssh-copy-id if available, otherwise manual approach
    if command -v ssh-copy-id &>/dev/null; then
        ssh-copy-id -i "$public_key_file" -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
    else
        # Manual approach
        ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
            "mkdir -p ~/.ssh && chmod 700 ~/.ssh && echo '${public_key}' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
    fi
    
    log "SUCCESS" "SSH key added to LXC"
}

# Configure OPNsense port forward
configure_opnsense_port_forward() {
    local wan_port="$1"
    local lxc_host="$2"
    local description="$3"
    
    log "INFO" "Configuring OPNsense port forward: WAN:${wan_port} → ${lxc_host}:22"
    
    # Get WAN IP for better rule specification (optional)
    local wan_ip
    wan_ip=$(get_wan_ip || true)
    
    # Add the port forward rule
    add_port_forward_rule "$wan_port" "$lxc_host" "22" "$description"
    
    log "SUCCESS" "OPNsense port forward configured"
}

# Reconfigure LXC SSH daemon
reconfigure_lxc_sshd() {
    local lxc_host="$1"
    local lxc_user="$2"
    local lxc_port="$3"
    local new_port="$4"
    
    log "INFO" "Reconfiguring LXC SSH daemon to listen on port ${new_port}..."
    
    # Backup original sshd_config
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak_$(date +%Y%m%d%H%M%S)"
    
    # Modify Port directive in sshd_config
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "sudo sed -i 's/^#*Port .*/Port ${new_port}/' /etc/ssh/sshd_config"
    
    # Ensure PermitRootLogin is set appropriately (adjust as needed for your security policy)
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "sudo sed -i 's/^#*PermitRootLogin .*/PermitRootLogin yes/' /etc/ssh/sshd_config"
    
    # Restart SSH service
    ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "sudo systemctl restart ssh"
    
    # Verify the service is listening on the new port
    sleep 2  # Give it a moment to start
    if ! ssh -p "$new_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 "echo 'SSD test'" 2>/dev/null; then
        log "ERROR" "SSH daemon failed to start on port ${new_port}"
        # Attempt to restore original config
        ssh -p "$lxc_port" "${lxc_user}@${lxc_host}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
            "sudo mv /etc/ssh/sshd_config.bak_* /etc/ssh/sshd_config && sudo systemctl restart ssh" || true
        return 1
    fi
    
    log "SUCCESS" "LXC SSH daemon reconfigured to port ${new_port} and restarted"
}

# Main execution
main() {
    log "INFO" "Starting homelab SSH access setup..."
    
    # Validate configuration
    if [[ -z "${LXC_HOST:-}" || -z "${LXC_USER:-}" ]]; then
        log "ERROR" "LXC_HOST and LXC_USER must be configured in config file"
        exit 1
    fi
    
    # Test connections
    check_opnsense_connection
    
    # Test LXC SSH connection (on original port)
    log "INFO" "Testing connection to LXC at ${LXC_HOST}:${LXC_SSH_PORT}..."
    if ! ssh -p "$LXC_SSH_PORT" "${LXC_USER}@${LXC_HOST}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 "echo 'Connection test'" 2>/dev/null; then
        log "ERROR" "Cannot connect to LXC at ${LXC_HOST}:${LXC_SSH_PORT}"
        log "ERROR" "Please verify:"
        log "ERROR" "  1. LXC_HOST is correct"
        log "ERROR" "  2. LXC_USER has SSH access"
        log "ERROR" "  3. Port ${LXC_SSH_PORT} is open and SSH is running"
        log "ERROR" "  4. Network connectivity between this script and LXC"
        exit 1
    fi
    log "SUCCESS" "LXC SSH connection successful"
    
    # Generate random WAN port
    local wan_port
    wan_port=$(generate_random_port "$MIN_PORT" "$MAX_PORT")
    log "INFO" "Selected random WAN port: $wan_port"
    
    # Generate unique description for this session
    local timestamp
    timestamp=$(date +%Y%m%d_%H%M%S)
    local rule_description="homelab-ssh-access-${timestamp}"
    
    # Generate SSH key pair
    local key_info
    key_info=$(generate_ssh_key "$SSH_KEY_NAME" "$SSH_KEY_BITS")
    local private_key=$(echo "$key_info" | cut -d' ' -f1)
    local public_key=$(echo "$key_info" | cut -d' ' -f2)
    local key_dir="${SCRIPT_DIR}/keys"
    
    # Configure OPNsense port forward
    configure_opnsense_port_forward "$wan_port" "$LXC_HOST" "$rule_description"
    
    # Add SSH key to LXC (using original port)
    add_ssh_key_to_lxc "$public_key" "$LXC_HOST" "$LXC_USER" "$LXC_SSH_PORT"
    
    # Reconfigure LXC SSH daemon to listen on the WAN port
    reconfigure_lxc_sshd "$LXC_HOST" "$LXC_USER" "$LXC_SSH_PORT" "$wan_port"
    
    # Create connection instructions
    local ssh_command="ssh -p ${wan_port} ${LXC_USER}@${OPNSENSE_URL%%://*}"
    # Extract hostname from URL for SSH command
    local ssh_host
    ssh_host=$(echo "$OPNSENSE_URL" | sed -e 's|^[^/]*//||' -e 's|/.*$||')
    ssh_command="ssh -p ${wan_port} ${LXC_USER}@${ssh_host}"
    
    # Save session info for cleanup
    local session_file="${SCRIPT_DIR}/.session_info"
    cat > "$session_file" <<EOF
WAN_PORT=${wan_port}
PRIVATE_KEY_FILE=${private_key}
PUBLIC_KEY_FILE=${public_key}
KEY_DIR=${key_dir}
RULE_DESCRIPTION=${rule_description}
LXC_HOST=${LXC_HOST}
LXC_USER=${LXC_USER}
ORIGINAL_PORT=${LXC_SSH_PORT}
TIMESTAMP=${timestamp}
EOF
    chmod 600 "$session_file"
    
    # Output connection details
    echo
    log "SUCCESS" "Homelab SSH access successfully configured!"
    echo
    echo "🔗 Connection Details:"
    echo "   Host: ${ssh_host}"
    echo "   Port: ${wan_port}"
    echo "   User: ${LXC_USER}"
    echo
    echo "🔑 SSH Key Files:"
    echo "   Private: ${private_key}"
    echo "   Public:  ${public_key}"
    echo
    echo "💻 SSH Command:"
    echo "   ${ssh_command}"
    echo
    echo "📝 To use:"
    echo "   ${ssh_command} -i ${private_key}"
    echo
    echo "🧹 To cleanup when finished:"
    echo "   ./${SCRIPT_DIR##*/}/cleanup-access.sh"
    echo
    
    # Send detailed Telegram notifications
    send_telegram "🔐 *Homelab SSH Access Configured*\n\n🌐 *Host:* \`${ssh_host}\`\n🔌 *Port:* \`${wan_port}\`\n👤 *User:* \`${LXC_USER}\`\n\n🔑 *SSH Command:*\n\`${ssh_command} -i ${private_key}\`\n\n🧹 *To cleanup:*\n\`./cleanup-access.sh\`"
    
    log "INFO" "Setup complete. Use the SSH command above to connect."
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi