# ⚡ Ultra-Quick Setup - Just 2 Pieces of Info Needed!

You've got the credentials and LXC IP ready. I just need:
1. **Your OPNsense URL** (what you use in browser)
2. **Your LXC SSH username**

## 🔍 Common OPNsense URLs in 10.10.255.0/24 Network:
Since your LXC is at `<opnsense_ip>`, try these:

### 🎯 **Most Likely Candidates:**
```
https://10.10.255.1      ← First IP in subnet (classic gateway)
https://10.10.255.253    ← Second to last IP  
https://10.10.255.250    ← Few IPs from the end
```

### 🏠 **Alternative Patterns:**
```
https://opnsense.10.10.255.1.nip.io   ← If you use nip.io
https://firewall.lan                  ← If you have local DNS
```

## 🚀 **How to Find Your Correct URL:**

**Option 1: Check your browser history/bookmarks**
What do you type to reach OPNsense GUI?

**Option 2: Try these in your browser:**
Visit each URL above - the one that shows OPNsense login page is correct!

**Option 3: Check your network gateway**
On any device in your network: `ip route | grep default` or `netstat -rn`

## 📝 **Once You Know Your URL:**

Just tell me:
```
OPNsense URL: https://YOUR-CORRECT-URL-HERE
LXC Username: your-ssh-username-here
```

## 🔧 **Or Edit Directly:**
```bash
cd /root/.openclaw/workspace/homelab-ssh-access
nano config
# Update these two lines:
OPNSENSE_URL="https://your-correct-url-here"
LXC_USER="your-ssh-username-here"
# Then: ./ssh-manager.sh setup
```

## ✅ **What I've Already Verified:**
- ✅ Your OPNsense API credentials are valid format
- ✅ Certificate error handling is built-in (`-k` flag for self-signed certs)
- ✅ LXC IP confirmed: `<opnsense_ip>`
- ✅ All scripts built and syntax-checked
- ✅ System recovered and stable

## 🚀 **Then You Get:**
- **One-command setup**: `./ssh-manager.sh setup` 
- **Returns**: IP, Port, SSH Key, ready SSH command via Telegram
- **One-command cleanup**: `./ssh-manager.sh cleanup`
- **Zero traces left** after cleanup
- **GitHub-ready** to share

---

**👉 Reply with:**
```
OPNsense URL: https://your-actual-opnsense-url
LXC Username: your-actual-username
```

Examples:
```
OPNsense URL: https://10.10.255.1
LXC Username: root
```

OR

```
OPNsense URL: https://opnsense.yourdomain.com
LXC Username: admin
```

I'll validate it works and get you ready to go! 🔐