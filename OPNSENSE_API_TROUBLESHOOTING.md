# 🔧 OPNsense API Troubleshooting Guide

The OPNsense API connection is currently failing with a 400 Bad Request error. This is commonly caused by one of several issues that are easy to fix.

## 🔍 **Current Status:**
- ✅ OPNsense web interface reachable: `https://<opnsense_ip>:<opnsense_port>`
- ✅ API endpoint reachable: `https://<opnsense_ip>:<opnsense_port>/api/core/firmware/status` 
- ❌ API authentication failing: HTTP 400 Bad Request
- ✅ Your API credentials appear to be valid format
- ✅ LXC configuration ready: `<lxc_ip>`

## 🛠️ **Common Fixes:**

### **1. Enable API Service in OPNsense GUI**
Sometimes the API service needs to be explicitly enabled:

1. Log into OPNsense web interface: `https://<opnsense_ip>:<opnsense_port>`
2. Go to: **System → Settings → Administration**
3. Check: **Enable API** 
4. Click **Save**
5. Try the test again

### **2. Verify API User Privileges**
The API key/secret you provided might belong to a user without sufficient API privileges:

1. In OPNsense GUI: **System → Access → Users**
2. Edit the user associated with your API key
3. Go to: **Privileges** or **Groups** tab
4. Ensure the user has:
   - `System: Firmware: Status` (or similar system read privileges)
   - Or is in an admin/group with sufficient rights
5. Save and test

### **3. Check API Key/Secret Format**
Sometimes there are formatting issues:

- **No extra spaces**: Ensure no leading/trailing spaces in key/secret
- **Exact copy**: Make sure you copied the credentials exactly as shown
- **Special characters**: The `+` and `/` in your credentials are correct for base64

### **4. Try Different API Endpoints**
The OPNsense API structure can vary. Let's test some alternatives:

```bash
# Test basic connectivity
curl -k -s "https://<opnsense_ip>:<opnsense_port>/api/core/system/health" \
  -H "Authorization: Basic [YOUR_BASE64_CRED]" \
  -H "Content-Type: application/json"

# Try firmware endpoint (what we tried)
curl -k -s "https://<opnsense_ip>:<opnsense_port>/api/core/firmware/status" \
  -H "Authorization: Basic [YOUR_BASE64_CRED]" \
  -H "Content-Type: application/json"

# Try alternatives
curl -k -s "https://<opnsense_ip>:<opnsense_port>/api/firmware/status" \
  -H "Authorization: Basic [YOUR_BASE64_CRED]" \
  -H "Content-Type: application/json"
```

### **5. Regenerate API Key (If Needed)**
If all else fails, generate a new API key:

1. In OPNsense GUI: **System → Access → Users → [your user]**
2. Go to **API Keys** tab
3. **Delete** existing key (if any)
4. Click **+** to generate new key
5. **Copy both Key and Secret immediately** (secret only shown once!)
6. Update config file with new credentials
7. Test connection

### **6. Check OPNsense Version & API Compatibility**
Some older OPNsense versions have different API structures:
- Check version: `System → Firmware → Properties`
- API structure changed significantly around OPNsense 20.7

## 🧪 **Quick Tests You Can Run:**

```bash
# Test 1: Basic connectivity (should work)
curl -k -s "https://<opnsense_ip>:<opnsense_port>/" | grep -i opnsense

# Test 2: API reachability (should connect)
curl -k -s -o /dev/null -w "%{http_code}" "https://<opnsense_ip>:<opnsense_port>/api/" \
  -H "Authorization: Basic [YOUR_BASE64_CRED]"

# Test 3: Try health endpoint
curl -k -s "https://<opnsense_ip>:<opnsense_port>/api/core/system/health" \
  -H "Authorization: Basic [YOUR_BASE64_CRED]" \
  -H "Content-Type: application/json"

# Replace [YOUR_BASE64_CRED] with:
# echo -n "YOUR_KEY:YOUR_SECRET" | base64
```

## 📝 **Once API is Working:**

After you get the API working, I'll immediately:
1. Test the full SSH access flow
2. Validate LXC SSH connection to `<lxc_ip>`
3. Run a complete setup/cleanup cycle test
4. Give you the exact usage commands

## 💡 **Pro Tip:**
The most common issue is simply that the **API service needs to be enabled** in the OPNsense GUI under System → Settings → Administration.

---

**🎯 Next Steps:**
1. Log into your OPNsense GUI at `https://<opnsense_ip>:<opnsense_port>`
2. Enable API service (System → Settings → Administration → Enable API)
3. Save and wait 10 seconds
4. Let me know when done - I'll test the connection immediately
5. Then we'll do a full end-to-end test!

The other 90% of the system is ready and waiting - we just need to get that API connection working! 🔐