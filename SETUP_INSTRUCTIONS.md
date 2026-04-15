# 🚀 Quick Setup Guide for Homelab SSH Access System

You've almost got everything ready! Just a few quick steps to complete the setup.

## 🔑 What You've Already Provided:
✅ **OPNsense API Credentials** - From the file you shared
✅ **LXC IP Address** - `10.10.255.254` 

## 📝 What You Need to Provide:

### 1. **OPNsense URL**
What is the URL you use to access your OPNsense web interface in your browser?
Common examples:
- `https://10.10.255.1` (if OPNsense is your gateway)
- `https://opnsense.yourdomain.com`
- `https://firewall.yourdomain.com`
- `https://192.168.1.1`

**Please tell me your OPNsense access URL and I'll update the config.**

### 2. **LXC SSH Username**
What username do you use to SSH into your LXC at `10.10.255.254`?
Common options: `root`, `admin`, `ubuntu`, `your_username`

## 🔧 Once You Provide This Information:

I'll:
1. Update the config file with your correct OPNsense URL and LXC username
2. Test the OPNsense API connection to verify credentials work
3. Test the LXC SSH connection
4. Run a full setup test to ensure everything works
5. Provide you with the complete usage instructions

## 🚀 Then You'll Be Able To:

**Create Access:**
```bash
./ssh-manager.sh setup
# Returns: IP, Port, SSH Key, and ready SSH command via Telegram
```

**Use Access:**
```bash
ssh -p [PORT] [USER]@[OPNSENSE_HOST] -i [KEY_FILE]
```

**Cleanup When Done:**
```bash
./ssh-manager.sh cleanup
# Removes all traces and restores original security
```

## 💡 Pro Tip:
For the fastest setup, you can also edit the config file directly:
```bash
nano /root/.openclaw/workspace/homelab-ssh-access/config
```

Just update:
- `OPNSENSE_URL="https://your-actual-opnsense-url"`
- `LXC_USER="your-actual-username"`

Then run: `./ssh-manager.sh setup`

---

**Reply with:**
1. Your OPNsense access URL (what you type in browser to reach OPNsense GUI)
2. Your LXC SSH username (what you use to SSH into 10.10.255.254)

And I'll get you ready to go! 🔐