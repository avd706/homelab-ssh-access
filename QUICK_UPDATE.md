# 🔄 UPDATE: Non-Standard OPNsense IP Detected

You mentioned you have a **non-standard IP for OPNsense** - this explains why we couldn't reach the API at `<opnsense_ip>:<opnsense_port>`.

## 📋 **What We Know:**
✅ **LXC IP**: `<lxc_ip>` (you confirmed this)
✅ **Your OPNsense API Credentials**: Valid format from the file you shared
✅ **OPNsense is on non-standard IP** (not `<opnsense_ip>`)
✅ **System is ready**: All scripts built, system recovered, waiting for config

## 🎯 **What I Need From You:**
Just **two quick pieces** to complete the setup:

### **1. 🔗 Your Actual OPNsense URL**
What is the **actual URL or IP:port** you use to reach OPNsense web interface?
Examples:
- `https://192.168.1.1:8443`
- `https://opnsense.yourlan.local`  
- `https://10.0.0.1:443`
- `https://firewall.home:<opnsense_port>`

### **2. 👤 Your LXC SSH Username** 
What username do you use to SSH into your LXC at `<lxc_ip>`?
Common: `root`, `admin`, `ubuntu`, or your username

## 🚀 **Once You Provide This:**
I'll immediately:
1. Update config with your correct OPNsense URL
2. Test API connection (verify credentials work)  
3. Test LXC SSH connection to `<lxc_ip>`
4. Run full validation
5. Give you exact usage commands

## 💡 **Example Reply:**
```
OPNsense URL: https://192.168.1.1:8443
LXC Username: root
```

## 🔧 **Or Edit Directly:**
```bash
cd /root/.openclaw/workspace/homelab-ssh-access
nano config
# Update:
OPNSENSE_URL="https://your-correct-opnsense-url"
LXC_USER="your-ssh-username"  
# Then: ./ssh-manager.sh setup
```

## 🚀 **What You Get:**
- **One-command setup**: `./ssh-manager.sh setup` → Returns IP, Port, SSH Key, ready command
- **One-command cleanup**: `./ssh-manager.sh cleanup` → Removes ALL traces
- **Zero persistence** - Clean state after every use  
- **Telegram alerts** (if configured) for setup/completion
- **GitHub-ready** to share - no secrets in shared files

---

**👉 Your turn! Reply with:**
```
OPNsense URL: https://your-actual-opnsense-url-here
LXC Username: your-actual-ssh-username-here
```

Once you give me these two pieces, I'll validate everything works and you'll be ready to create secure, temporary SSH access to your homelab with just one command! 🔐

**What's your actual OPNsense URL and LXC SSH username?**