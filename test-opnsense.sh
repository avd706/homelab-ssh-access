#!/bin/bash
#
# OPNsense Connection Test
# Simple test to verify API connectivity
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/opnsense-api.sh"

# Load configuration
if [[ -f "${SCRIPT_DIR}/config" ]]; then
    source "${SCRIPT_DIR}/config"
elif [[ -f "${SCRIPT_DIR}/config.example" ]]; then
    source "${SCRIPT_DIR}/config.example"
fi

echo "🧪 Testing OPNsense API Connection..."
echo "URL: ${OPNSENSE_URL:-Not configured}"
echo

if [[ -z "${OPNSENSE_URL:-}" || -z "${OPNSENSE_API_KEY:-}" || -z "${OPNSENSE_API_SECRET:-}" ]]; then
    echo "❌ Error: OPNsense configuration incomplete"
    echo "Please configure OPNSENSE_URL, OPNSENSE_API_KEY, and OPNSENSE_API_SECRET"
    exit 1
fi

if test_connection; then
    echo "✅ SUCCESS: OPNsense API connection established"
    
    # Try to get some basic info
    echo
    echo "📡 Fetching system information..."
    if firmware_info=$(opnsense_api "core/firmware/status"); then
        version=$(echo "$firmware_info" | jq -r '.version // "unknown"')
        echo "   Version: $version"
    fi
    
    if interfaces_info=$(opnsense_api "interfaces/overview/wan"); then
        wan_ip=$(echo "$interfaces_info" | jq -r '.wan.ipaddr // "unknown"')
        echo "   WAN IP: $wan_ip"
    fi
    
    echo
    echo "🚀 Ready to configure SSH access!"
else
    echo "❌ FAILED: Cannot connect to OPNsense API"
    echo
    echo "🔍 Troubleshooting tips:"
    echo "   1. Verify OPNSENSE_URL is correct (include https://)"
    echo "   2. Check that OPNSENSE_API_KEY and OPNSENSE_API_SECRET are correct"
    echo "   3. Ensure your OPNsense allows API access from this network"
    echo "   4. Check that the API user has sufficient privileges"
    echo "   5. Verify network connectivity and firewall rules"
    exit 1
fi