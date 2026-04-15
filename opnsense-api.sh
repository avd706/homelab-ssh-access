#!/bin/bash

# Load configuration if available
if [[ -f "./config" ]]; then
    source ./config
elif [[ -f "../config" ]]; then
    source ../config
fi

# Check for required configuration
if [[ -z "${OPNSENSE_URL:-}" || -z "${OPNSENSE_API_KEY:-}" || -z "${OPNSENSE_API_SECRET:-}" ]]; then
    echo "Error: OPNsense configuration not found. Please set OPNSENSE_URL, OPNSENSE_API_KEY, and OPNSENSE_API_SECRET"
    exit 1
fi

# Remove trailing slash from URL if present
OPNSENSE_URL="${OPNSENSE_URL%/}"
# API endpoint
API_URL="${OPNSENSE_URL}/api"
# Curl options for OPNsense API
CURL_OPTS=(
    -s
    -S
    -k  # Allow self-signed certificates (common in homelab)
)

# Authentication
auth_header() {
    printf "Authorization: Basic %s" "$(printf "%s:%s" "$OPNSENSE_API_KEY" "$OPNSENSE_API_SECRET" | base64 -w 0)"
}

# Make API request
opnsense_api() {
    local endpoint="$1"
    local method="${2:-GET}"
    local data="${3:-}"
    
    local url="${API_URL}/${endpoint}"
    
    local curl_cmd=(curl "${CURL_OPTS[@]}" -H "$(auth_header)" -X "$method")
    
    if [[ -n "$data" && "$method" != "GET" ]]; then
        curl_cmd+=(-d "$data")
        curl_cmd+=(-H "Content-Type: application/json")
    fi
    
    curl_cmd+=("$url")
    
    # Execute and capture response
    local response
    response=$("${curl_cmd[@]}")
    
    # Check for HTTP errors
    if [[ -n "$data" && "$method" != "GET" ]]; then
        http_code=$(curl "${CURL_OPTS[@]}" -H "$(auth_header)" -H "Content-Type: application/json" -X "$method" -w "%{http_code}" -o /dev/null "$url" || true)
    else
        http_code=$(curl "${CURL_OPTS[@]}" -H "$(auth_header)" -X "$method" -w "%{http_code}" -o /dev/null "$url" || true)
    fi
    
    if [[ "$http_code" != "200" ]]; then
        echo "Error: OPNsense API request failed with HTTP $http_code"
        echo "Response: $response"
        return 1
    fi
    
    echo "$response"
}

# Get firewall NAT rules
get_nat_rules() {
    opnsense_api "firewall/nat/outbound/searchJson"
}

# Add NAT rule (port forward)
add_port_forward_rule() {
    local wan_port="$1"
    local lxc_host="$2"
    local lxc_port="${3:-22}"
    local description="$4"
    
    # Create rule configuration
    local rule_data=$(cat <<EOF
{
    "rule": {
        "interface": "wan",
        "protocol": "tcp",
        "source": {
            "any": ""
        },
        "destination": {
            "address": "${OPNSENSE_IP:-any}",
            "port": "${wan_port}"
        },
        "target": "${lxc_host}",
        "local-port": "${lxc_port}",
        "descr": "${description}"
    }
}
EOF
)
    
    # Add the rule
    opnsense_api "firewall/nat/outbound/add" "POST" "$rule_data"
}

# Remove NAT rule by description
remove_nat_rule_by_description() {
    local description="$1"
    
    # Search for rules matching description
    local search_data=$(cat <<EOF
    {
        "search": {
            "filters": [
                {
                    "field": "descr",
                    "value": "${description}",
                    "operator": "="
                }
            ]
        }
    }
EOF
)
    
    local result
    result=$(opnsense_api "firewall/nat/outbound/searchJson" "POST" "$search_data")
    
    # Extract UUIDs of matching rules
    local uuids
    uuids=$(echo "$result" | jq -r '.rows[].uuid // empty' 2>/dev/null || true)
    
    if [[ -z "$uuids" ]]; then
        echo "No NAT rules found matching description: $description"
        return 0
    fi
    
    # Remove each matching rule
    while IFS= read -r uuid; do
        if [[ -n "$uuid" ]]; then
            opnsense_api "firewall/nat/outbound/del/${uuid}" "DELETE"
            echo "Removed NAT rule: $uuid"
        fi
    done <<< "$uuids"
}

# Get WAN interface IP (for rule creation)
get_wan_ip() {
    opnsense_api "interfaces/overview/wan" | jq -r '.wan.ipaddr'
}

# Test API connection
test_connection() {
    opnsense_api "core/firmware/status" >/dev/null 2>&1
}
