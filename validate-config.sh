#!/bin/bash
#
# Configuration Validation Script
# Checks your homelab-ssh-access setup for common issues
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/opnsense-api.sh"

# Load configuration
if [[ -f "${SCRIPT_DIR}/config" ]]; then
    source "${SCRIPT_DIR}/config"
elif [[ -f "${SCRIPT_DIR}/config.example" ]]; then
    source "${SCRIPT_DIR}/config.example"
else
    echo "Error: No configuration file found. Please copy config.example to config and customize it."
    exit 1
fi

echo "🔍 Homelab SSH Access Configuration Validator"
echo "=============================================="
echo

# Check required variables
checks_passed=0
checks_total=0

check_config() {
    local var_name="$1"
    local var_value="${!var_name:-}"
    local description="$2"
    local optional="${3:-false}"
    
    checks_total=$((checks_total + 1))
    
    if [[ -z "$var_value" && "$optional" == "false" ]]; then
        echo "❌ $var_name: NOT SET ($description)"
        return 1
    elif [[ -n "$var_value" ]]; then
        echo "✅ $var_name: SET ($description)"
        checks_passed=$((checks_passed + 1))
        return 0
    else
        echo "⚠️  $var_name: NOT SET ($description) [OPTIONAL]"
        checks_passed=$((checks_passed + 1))  # Count optional as passed
        return 0
    fi
}

# Required OPNsense settings
echo "🔧 OPNsense Configuration:"
check_config "OPNSENSE_URL" "OPNsense URL (e.g., https://opnsense.yourdomain.com)"
check_config "OPNSENSE_API_KEY" "OPNsense API Key"
check_config "OPNSENSE_API_SECRET" "OPNsense API Secret"

echo
echo "🖥️  LXC Configuration:"
check_config "LXC_HOST" "LXC container IP address or hostname"
check_config "LXC_USER" "Username for LXC SSH access"
check_config "LXC_SSH_PORT" "Current SSH port on LXC (usually 22)"

echo
echo "📱 Telegram Configuration (Optional):"
check_config "TELEGRAM_BOT_TOKEN" "Telegram Bot Token from @BotFather" true
check_config "TELEGRAM_CHAT_ID" "Telegram Chat ID for notifications" true

echo
echo "🔐 SSH Key Configuration:"
check_config "SSH_KEY_NAME" "Base name for SSH key files" false "homelab_temp_access"
check_config "SSH_KEY_BITS" "SSH key strength in bits" false "4096"

echo
echo "🔢 Port Range:"
check_config "MIN_PORT" "Minimum port for random selection" false "10000"
check_config "MAX_PORT" "Maximum port for random selection" false "65535"

echo
echo "📊 Results: $checks_passed/$checks_total checks passed"
echo

if [[ $checks_passed -eq $checks_total ]]; then
    echo "🎉 All required configuration checks passed!"
    echo
    echo "🚀 Next steps:"
    echo "   1. Test OPNsense connection: ./opnsense-api.sh && echo 'API OK'"
    echo "   2. Test LXC SSH: ssh ${LXC_USER}@${LXC_HOST} -p ${LXC_SSH_PORT}"
    echo "   3. Run setup: ./setup-access.sh"
    echo "   4. When done: ./cleanup-access.sh"
else
    echo "⚠️  Please complete the required configuration above"
    echo "   Copy config.example to config and edit the values"
    exit 1
fi