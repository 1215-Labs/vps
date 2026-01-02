# Quick Start Guide

## 🎯 What You Have

A complete recovery of your Hostinger VPS AI automation platform with:
- **8 Docker services** running (n8n, OpenWebUI, Ollama, etc.)
- **Complete configurations** extracted from running containers
- **Custom images** saved (yt-dlp: 215MB, demucs: 566MB)
- **Documentation** reconstructed from live system
- **Backup scripts** for ongoing maintenance

## ⚡ Immediate Next Steps

### 1. Push to GitHub (5 minutes)

```bash
# Add your SSH key to GitHub first!
# Copy this key and add at: https://github.com/settings/keys
cat ~/.ssh/id_ed25519.pub

# After adding to GitHub, test connection:
ssh -T git@github.com

# Create repo on GitHub, then push:
cd ~/recovery
git remote add origin git@github.com:YOUR_USERNAME/YOUR_REPO.git
git branch -M main
git push -u origin main
```

### 2. Backup Current State (2 minutes)

```bash
cd ~/recovery
./scripts/backup-volumes.sh ~/backups-$(date +%Y%m%d)
```

### 3. Verify Services (1 minute)

```bash
# Check all containers are running
docker ps

# Check n8n workflows
docker exec n8n ls -la /home/node/.n8n/workflows/

# Check Ollama models  
docker exec ollama ollama list
```

## 📁 Repository Structure

```
recovery/
├── README.md                   # Main documentation
├── DEVELOPMENT.md             # Original dev guide
├── GITHUB_SETUP.md           # SSH setup instructions
├── QUICK_START.md            # This file
├── docker-compose.yml        # Service orchestration
├── docker/                   # Container configs (8 files)
├── volumes/                  # Volume mappings (7 files)
├── scripts/
│   ├── backup-volumes.sh    # Backup utility
│   └── restore-volumes.sh   # Restore utility
├── custom-images/
│   ├── README.md
│   ├── yt-dlp.tar.gz       # 215MB (gitignored)
│   └── demucs.tar.gz       # 566MB (gitignored)
├── nginx/
│   └── configs.tar.gz      # Web server config
└── n8n-workflows/
    └── data.tar.gz         # Workflow export (362KB)
```

## �� Common Tasks

### Start All Services
```bash
cd ~/recovery
docker compose up -d
```

### Stop All Services
```bash
docker compose down
```

### View Logs
```bash
docker compose logs -f [service-name]
# Example: docker compose logs -f n8n
```

### Backup Everything
```bash
./scripts/backup-volumes.sh ~/daily-backup
```

### Restore from Backup
```bash
./scripts/restore-volumes.sh ~/daily-backup
docker compose restart
```

### Export n8n Workflows (if API key available)
```bash
# Get API key from container
docker exec n8n env | grep N8N_API_KEY

# Export workflows
curl -H "X-N8N-API-KEY: your-key" \
  http://localhost:5678/api/v1/workflows > workflows.json
```

### Update a Service
```bash
docker compose pull [service-name]
docker compose up -d [service-name]
```

## 🌐 Access Points

- **n8n**: http://your-server-ip:5678 or https://n8n.1215group.com
- **OpenWebUI**: http://your-server-ip:3000
- **Ollama**: http://localhost:11434 (internal)

## 🔐 Security Checklist

- [ ] SSH key added to GitHub
- [ ] Changed default passwords
- [ ] Set up firewall rules (`ufw allow 80,443,22/tcp`)
- [ ] SSL certificates configured (`certbot --nginx`)
- [ ] Environment secrets documented separately
- [ ] Regular backups scheduled (cron)

## 📊 Resource Usage

**Current allocation**:
- Docker volumes: ~10GB
- Custom images: 781MB
- Media storage: Variable (check `/root/videos`)

**Check usage**:
```bash
docker system df
du -sh /var/lib/docker/volumes/*
df -h
```

## 🚨 Emergency Recovery

If containers fail to start:

```bash
# 1. Check container logs
docker compose logs

# 2. Verify volumes exist
docker volume ls | grep hostinger

# 3. Recreate volumes if needed
docker volume create hostinger_n8n_data
docker volume create hostinger_openwebui_data
docker volume create hostinger_ollama_data

# 4. Restore from backup
./scripts/restore-volumes.sh ~/backups-YYYYMMDD

# 5. Restart services
docker compose up -d
```

## 📚 Additional Resources

- **Main Docs**: [README.md](README.md)
- **Dev Guide**: [DEVELOPMENT.md](DEVELOPMENT.md)
- **GitHub Setup**: [GITHUB_SETUP.md](GITHUB_SETUP.md)
- **Custom Images**: [custom-images/README.md](custom-images/README.md)

## 💡 Tips

1. **Always test locally** before deploying changes
2. **Backup before updates**: Run `backup-volumes.sh` before any major changes
3. **Monitor logs**: Use `docker compose logs -f` to catch issues early
4. **Keep docs updated**: Document any configuration changes
5. **Version control**: Commit and push changes regularly

## 🆘 Getting Help

If you encounter issues:
1. Check logs: `docker compose logs [service]`
2. Review docs: Start with [README.md](README.md)
3. Verify volumes: `docker volume inspect hostinger_n8n_data`
4. Test connectivity: `docker exec [container] ping google.com`

---

**Status**: ✅ Recovery complete, ready to push to GitHub
**Location**: `/root/recovery/`
**Size**: 782MB total (most in gitignored archives)
