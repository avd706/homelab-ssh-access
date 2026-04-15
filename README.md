# Homelab SSH Access Manager

A secure, automated system for managing temporary SSH access to your homelab through OPNsense firewall.

## Features

- 🔒 **Secure Temporary Access**: Random WAN port allocation for each session
- 🚪 **OPNsense Integration**: Automatic firewall rule creation/removal
- 🔑 **SSH Key Management**: Automatic key generation and deployment
- ⚙️ **SSH Daemon Reconfiguration**: Dynamic port configuration
- 📱 **Telegram Notifications**: Real-time access details and cleanup confirmation
- 🧹 **Automatic Cleanup**: Complete removal of access when session ends
- 📤 **GitHub Ready**: No hardcoded secrets, configuration via environment variables

## Components

1. `setup-access.sh` - Creates temporary SSH access
2. `cleanup-access.sh` - Removes access and restores security
3. `config.example` - Configuration template
4. `opnsense-api.sh` - Helper for OPNsense API interactions
5. `ssh-manager.sh` - Main orchestration script

## Security Features

- No hardcoded credentials or API keys
- Uses environment variables for configuration
- Automatic key generation and cleanup
- Firewall rules are temporary and self-cleaning
- SSH daemon restored to default port (22) after use
- Complete audit trail through Telegram notifications

## Usage

```bash
# Setup access (run when you need SSH)
./setup-access.sh

# When done, cleanup (run when finished)
./cleanup-access.sh
```

## Configuration

Copy `config.example` to `config` and fill in your values:

```bash
cp config.example config
```

Edit `config` with your OPNsense details and LXC information.

## Requirements

- OPNsense with API access enabled
- SSH access to your LXC container
- Telegram bot for notifications (optional but recommended)
- bash, curl, ssh-keygen, ssh
- jq (for JSON parsing)

## Environment Variables

Create a `.env` file or export these variables:

```bash
# OPNsense Configuration
OPNSENSE_URL="https://your-opnsense.domain"
OPNSENSE_API_KEY="your_api_key_here"
OPNSENSE_API_SECRET="your_api_secret_here"

# LXC Configuration
LXC_HOST="your-lxc-ip-address"
LXC_USER="your-lxc-username"
LXC_SSH_PORT=22  # Current SSH port of LXC

# Telegram Configuration (Optional)
TELEGRAM_BOT_TOKEN="your_bot_token"
TELEGRAM_CHAT_ID="your_chat_id"

# SSH Key Configuration
SSH_KEY_NAME="homelab_temp_access"
SSH_KEY_BITS=4096
```

## How It Works

### Setup Process
1. Generates random WAN port (10000-65535)
2. Creates SSH key pair (`ssh-keygen`)
3. Adds OPNsense port forward rule (WAN:random_port → LXC:22)
4. Copies public key to LXC (`ssh-copy-id`)
5. Reconfigures LXC SSH daemon to listen on random port
6. Restarts SSH daemon on LXC
7. Sends Telegram notifications with connection details
8. Outputs SSH command for easy use

### Cleanup Process
1. Removes OPNsense port forward rule
2. Deletes SSH key from LXC authorized_keys
3. Removes local SSH key pair
4. Restores LXC SSH daemon to port 22
5. Restarts SSH daemon on LXC
6. Sends Telegram confirmation
7. Securely wipes temporary files

## Safety Notes

- Always run cleanup when finished
- Scripts check for existing rules/keys to prevent conflicts
- Random port selection minimizes collision risk
- All operations are logged and notified via Telegram
- No persistent state left after cleanup

## License

MIT - Feel free to share and modify!

## Disclaimer

Test thoroughly in a non-production environment first. You are responsible for your own network security.