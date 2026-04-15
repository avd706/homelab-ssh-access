#!/bin/bash
#
# Homelab SSH Access Manager
# Main orchestration script for temporary SSH access
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

print_help() {
    cat << EOF
Usage: $0 [COMMAND] [OPTIONS]

Manage temporary SSH access to your homelab through OPNsense firewall.

Commands:
  setup     Create temporary SSH access (random port, key generation, firewall rule)
  cleanup   Remove temporary access and restore original security state
  validate  Check your configuration for common issues
  test      Test OPNsense API connection
  status    Show current session status (if any)
  help      Show this help message

Examples:
  $0 setup          # Create temporary access
  $0 cleanup        # Remove access when done
  $0 validate       # Check your config
  $0 test           # Test OPNsense connection

The setup command will:
  1. Generate a random WAN port (10000-65535)
  2. Create an SSH key pair
  3. Configure OPNsense to forward WAN:random_port → LXC:22
  4. Install the SSH key on your LXC
  5. Reconfigure LXC SSH to listen on the random port
  6. Restart SSH daemon on LXC
  7. Provide you with the SSH command to use
  8. Send notifications via Telegram (if configured)

The cleanup command will reverse all of the above steps.

Security Notes:
  - All secrets are stored in environment variables or config file
  - No hardcoded credentials - safe for GitHub sharing
  - Automatic cleanup removes all traces of temporary access
  - Random port selection reduces collision risk
  - Complete audit trail via Telegram (when configured)

Configuration:
  Copy config.example to config and edit the values, or use environment variables.
  See config.example for all available options.

EOF
}

# Check if we're being sourced or executed
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Being executed - handle commands
    if [[ $# -eq 0 ]]; then
        print_help
        exit 0
    fi
    
    case "$1" in
        setup)
            shift
            exec "${SCRIPT_DIR}/setup-access.sh" "$@"
            ;;
        cleanup)
            shift
            exec "${SCRIPT_DIR}/cleanup-access.sh" "$@"
            ;;
        validate)
            shift
            exec "${SCRIPT_DIR}/validate-config.sh" "$@"
            ;;
        test)
            shift
            exec "${SCRIPT_DIR}/test-opnsense.sh" "$@"
            ;;
        status)
            # Show current session info
            session_file="${SCRIPT_DIR}/.session_info"
            if [[ -f "$session_file" ]]; then
                echo "📋 Current Session Info:"
                echo "---------------------"
                # shellcheck disable=SC1090
                source "$session_file"
                echo "WAN Port: ${WAN_PORT:-Not set}"
                echo "Rule Description: ${RULE_DESCRIPTION:-Not set}"
                echo "LXC Host: ${LXC_HOST:-Not set}"
                echo "LXC User: ${LXC_USER:-Not set}"
                echo "Original Port: ${ORIGINAL_PORT:-Not set}"
                echo "Timestamp: ${TIMESTAMP:-Not set}"
                echo
                echo "🔑 Key Files:"
                echo "   Private: ${PRIVATE_KEY_FILE:-Not set}"
                echo "   Public:  ${PUBLIC_KEY_FILE:-Not set}"
                echo
                echo "🕒 Session started: $(date -d @${TIMESTAMP:-0} 2>/dev/null || echo "Unknown")"
            else
                echo "📭 No active session found"
                echo "💡 Run './ssh-manager.sh setup' to create temporary access"
            fi
            ;;
        help)
            print_help
            ;;
        *)
            echo "Error: Unknown command '$1'"
            echo
            print_help
            exit 1
            ;;
    esac
else
    # Being sourced - make functions available
    :
fi