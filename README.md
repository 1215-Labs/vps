# Hostinger VPS - AI Automation Platform Recovery

Complete recovery snapshot of the production VPS running AI workflow automation and media processing services.

## 🎯 What This Repository Contains

This repository is a **reverse-engineered snapshot** from a live Hostinger VPS that lost its original source code. It contains:

- Complete Docker service configurations
- n8n workflow automation platform setup
- AI inference stack (Ollama + Open WebUI)
- Custom media processing pipeline (yt-dlp, demucs, ffmpeg)
- NGINX reverse proxy configurations
- Production environment documentation

## 📦 Services Architecture

| Service | Image | Purpose | Port |
|---------|-------|---------|------|
| **n8n** | docker.n8n.io/n8nio/n8n | Workflow automation & orchestration | 5678 |
| **Open WebUI** | ghcr.io/open-webui/open-webui | AI chat interface | 3000 |
| **Ollama** | ollama/ollama | Local LLM inference engine | 11434 |
| **n8n-MCP** | ghcr.io/czlonkowski/n8n-mcp | Claude Code integration | - |
| **n8n-runners** | n8nio/runners | Distributed task execution | 5680 |
| **FFmpeg** | linuxserver/ffmpeg | Media transcoding | - |
| **yt-dlp** | hostinger-yt-dlp (custom) | YouTube media downloader | - |
| **Demucs** | hostinger-demucs (custom) | AI audio source separation | - |

## 🗂️ Repository Structure

```
recovery/
├── docker-compose.yml          # Complete service orchestration
├── docker/                     # Individual container configs
│   ├── n8n-config.json
│   ├── open-webui-config.json
│   ├── ollama-config.json
│   └── ...
├── volumes/                    # Volume mappings
│   ├── hostinger_n8n_data.json
│   ├── hostinger_ollama_data.json
│   └── hostinger_openwebui_data.json
├── nginx/                      # Web server configuration
│   └── configs.tar.gz
├── n8n-workflows/              # Exported workflows
│   └── data.tar.gz
├── custom-images/              # Custom Docker images
│   ├── yt-dlp.tar.gz (215M)
│   └── demucs.tar.gz (566M)
└── scripts/                    # Utility scripts
```

## 🚀 Quick Start

### Prerequisites
- Docker & Docker Compose
- 4GB+ RAM
- 20GB+ disk space

### 1. Restore from Backup

```bash
# Clone this repository
git clone <your-repo-url>
cd recovery

# Create volumes
docker volume create hostinger_n8n_data
docker volume create hostinger_openwebui_data
docker volume create hostinger_ollama_data

# Load custom images
docker load < custom-images/yt-dlp.tar.gz
docker load < custom-images/demucs.tar.gz

# Start services
docker compose up -d
```

### 2. Restore n8n Workflows

```bash
# Extract workflows to n8n volume
docker run --rm -v hostinger_n8n_data:/data -v $(pwd)/n8n-workflows:/backup \
  alpine tar xzf /backup/data.tar.gz -C /data

# Restart n8n
docker compose restart n8n
```

### 3. Restore NGINX Configuration

```bash
# Extract configs
sudo tar xzf nginx/configs.tar.gz -C /

# Test configuration
sudo nginx -t

# Reload
sudo systemctl reload nginx
```

## 🔐 Security Considerations

**⚠️ IMPORTANT**: This recovery contains sanitized configurations. You must:

1. **Set up SSL certificates** (Let's Encrypt recommended)
   ```bash
   sudo certbot --nginx -d your-domain.com
   ```

2. **Configure secrets** - Set these environment variables:
   - `N8N_ENCRYPTION_KEY` - n8n data encryption
   - `N8N_USER_MANAGEMENT_JWT_SECRET` - JWT signing
   - Database credentials (if using external DB)
   - API keys for integrations

3. **Review firewall rules**
   ```bash
   sudo ufw allow 80/tcp
   sudo ufw allow 443/tcp
   sudo ufw allow 22/tcp
   sudo ufw enable
   ```

4. **Secure Docker socket** - The n8n container has Docker socket access for workflow automation

## 🛠️ Custom Images

### yt-dlp Container
YouTube downloader with latest yt-dlp version. Used for karaoke video acquisition.

**Rebuild:**
```bash
# If you have the original Dockerfile
cd custom-images/yt-dlp-source/
docker build -t hostinger-yt-dlp:latest .
```

### Demucs Container
AI-powered audio source separation for karaoke instrumental/vocal splitting.

**Rebuild:**
```bash
# If you have the original Dockerfile
cd custom-images/demucs-source/
docker build -t hostinger-demucs:latest .
```

## 📋 Production Configuration

### Domain Configuration
- **n8n**: https://n8n.1215group.com
- **Open WebUI**: Proxied through NGINX on port 3000

### Volume Mounts
- `/root/videos` - Media storage for karaoke pipeline
- `/var/www/karaoke` - Karaoke web UI files
- `/var/run/docker.sock` - Docker API access for n8n

### Environment Variables
See `docker-compose.yml` for complete environment configuration.

## 🔄 Backup & Recovery

### Create Backup
```bash
# Backup all volumes
./scripts/backup-volumes.sh

# Backup n8n workflows via API
curl -H "X-N8N-API-KEY: YOUR_KEY" \
  https://n8n.1215group.com/api/v1/workflows \
  > n8n-workflows-backup.json
```

### Restore from Backup
```bash
# Restore volumes
./scripts/restore-volumes.sh
```

## 📊 Monitoring

### Check Service Health
```bash
docker compose ps
docker compose logs -f [service-name]
```

### Resource Usage
```bash
docker stats
```

## 🐛 Troubleshooting

### Services Won't Start
```bash
# Check logs
docker compose logs [service-name]

# Verify volumes
docker volume ls

# Check permissions
ls -la /var/lib/docker/volumes/
```

### n8n Workflows Missing
```bash
# Re-extract workflows
docker exec n8n ls -la /home/node/.n8n/workflows/
```

### Ollama Models Not Found
```bash
# List models
docker exec ollama ollama list

# Pull required models
docker exec ollama ollama pull qwen2.5-coder:7b
```

## 📝 Development

### Local Development Setup
For local development without VPS dependencies:

1. Remove NGINX-specific configurations
2. Adjust domain names to localhost
3. Use host networking for Ollama
4. Disable SSL/HTTPS requirements

See [DEVELOPMENT.md](DEVELOPMENT.md) for detailed development guide.

## 🚨 Recovery Notes

This repository was created by reverse-engineering a running production VPS after source code loss. 

**Recovery Date**: January 2, 2026  
**Original VPS**: Hostinger srv1233482  
**Recovery Method**: Docker inspect + volume backups + configuration exports

### What Was Recovered
- ✅ All container configurations
- ✅ Volume mappings and data
- ✅ n8n workflows (362KB exported)
- ✅ NGINX configurations
- ✅ Custom Docker images (781MB total)
- ✅ Ollama model list

### What Needs Reconstruction
- ⚠️ Original Dockerfiles for custom images
- ⚠️ Build scripts and CI/CD pipelines
- ⚠️ Environment variable documentation
- ⚠️ API keys and secrets
- ⚠️ SSL certificate automation

## 📚 Additional Resources

- [n8n Documentation](https://docs.n8n.io/)
- [Open WebUI Docs](https://docs.openwebui.com/)
- [Ollama Models](https://ollama.com/library)
- [Docker Compose Reference](https://docs.docker.com/compose/)

## 🤝 Contributing

Since this is a recovery project, contributions are welcome to:
- Document missing build processes
- Improve security configurations
- Add monitoring and alerting
- Create automated backup scripts

## 📄 License

[Specify your license]

## 🆘 Support

For issues related to this recovery or deployment questions, please open an issue.

---

**⚠️ Disclaimer**: This is a recovered production system. Always review and test configurations before deploying to production.
