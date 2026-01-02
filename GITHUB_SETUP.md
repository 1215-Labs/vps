# GitHub SSH Setup Instructions

## ✅ SSH Key Generated

Your SSH public key has been generated:

```
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFM5hgfuWe5N2ptPFJe/Mmp7cVSONIZzECJQg4wKHNpu root@srv1233482-hostinger
```

## 📋 Next Steps to Connect to GitHub

### 1. Add SSH Key to GitHub

1. **Copy the public key above** (already displayed in terminal)
   
2. **Go to GitHub.com**:
   - Navigate to: https://github.com/settings/keys
   - Or: GitHub → Settings → SSH and GPG keys → New SSH key

3. **Add the key**:
   - **Title**: `Hostinger VPS srv1233482`
   - **Key**: Paste the public key shown above
   - Click **Add SSH key**

### 2. Test GitHub Connection

```bash
ssh -T git@github.com
```

You should see:
```
Hi username! You've successfully authenticated...
```

### 3. Add GitHub Remote

**If you already have a GitHub repository**, add it as remote:

```bash
cd ~/recovery
git remote add origin git@github.com:YOUR_USERNAME/YOUR_REPO_NAME.git
git branch -M main
git push -u origin main
```

**If you need to create a new repository**:

1. Go to https://github.com/new
2. Create repository (e.g., `hostinger-vps-recovery`)
3. **Do NOT initialize** with README (we already have one)
4. Run:

```bash
cd ~/recovery
git remote add origin git@github.com:YOUR_USERNAME/hostinger-vps-recovery.git
git branch -M main
git push -u origin main
```

### 4. Verify Push

After pushing, visit your GitHub repository URL to verify all files are there.

## 🔐 Alternative: Use HTTPS with Personal Access Token

If you prefer HTTPS over SSH:

1. **Create Personal Access Token**:
   - Go to: https://github.com/settings/tokens
   - Generate new token (classic)
   - Select scopes: `repo` (full control)
   - Copy the token

2. **Use HTTPS remote**:
```bash
cd ~/recovery
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPO_NAME.git
git branch -M main
git push -u origin main
```

3. **When prompted**:
   - Username: your GitHub username
   - Password: paste the personal access token (NOT your GitHub password)

## 📦 What's Ready to Push

Your recovery repository contains:

- ✅ `docker-compose.yml` - Complete service orchestration
- ✅ `README.md` - Comprehensive documentation
- ✅ Container configurations (8 services)
- ✅ Volume mappings
- ✅ Backup/restore scripts
- ✅ `.gitignore` (excluding large files and secrets)
- ✅ Custom image documentation

**Size**: ~22 files, 3,079 lines of code/config

**Note**: Large binary files (custom-images/*.tar.gz, nginx/configs.tar.gz, n8n-workflows/data.tar.gz) are already gitignored. You may want to store these separately or use Git LFS.

## 🚀 After Pushing

Once pushed to GitHub, you can:

1. **Clone to local machine** for development:
   ```bash
   git clone git@github.com:YOUR_USERNAME/YOUR_REPO_NAME.git
   ```

2. **Set up automated backups** to push regularly:
   ```bash
   # Add to crontab
   0 2 * * * cd ~/recovery && ./scripts/backup-volumes.sh && git add -A && git commit -m "Auto backup $(date)" && git push
   ```

3. **Enable GitHub Actions** for CI/CD

## 🐛 Troubleshooting

**If push fails with "Permission denied"**:
```bash
# Verify key is loaded
ssh-add -l

# Test connection
ssh -vT git@github.com
```

**If you need to regenerate key**:
```bash
ssh-keygen -t ed25519 -C "your_email@example.com" -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub  # Add this to GitHub
```

## 📝 Current Git Status

- ✅ Repository initialized in `/root/recovery/`
- ✅ All files committed
- ✅ SSH key generated and loaded
- ✅ Git user configured (`Hostinger VPS <vps@1215group.com>`)
- ⏳ **Waiting**: Add SSH key to GitHub and push

---

**Ready to proceed!** Add the SSH key to GitHub and run the push commands above.
