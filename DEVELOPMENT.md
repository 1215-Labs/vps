# Development Guide

Complete build documentation for the Hostinger VPS AI Automation Platform. This guide covers what was built, how it was built, architecture decisions, current status, and next steps.

## Table of Contents

1. [What We Built](#what-we-built)
2. [Platform Architecture](#platform-architecture)
3. [Infrastructure Decisions](#infrastructure-decisions)
4. [Build Process](#build-process)
5. [Local Development Setup](#local-development-setup)
6. [Source of Truth & Development Flow](#source-of-truth--development-flow)
7. [Service Configuration](#service-configuration)
8. [Security Implementation](#security-implementation)
9. [Current Status](#current-status)
10. [Next Steps](#next-steps)
11. [Troubleshooting](#troubleshooting)
12. [Change Log](#change-log)

---

## What We Built

### Platform Overview

A self-hosted AI inference and workflow automation platform with two modes of operation:

1. **Remote Mode**: Claude Code running directly on VPS with n8n-mcp
2. **Local Mode**: Claude Code running locally, connecting to VPS n8n via SSH

### Capabilities

| Capability | Implementation | Status |
|------------|----------------|--------|
| Local LLM Inference | Ollama (CPU-only, GGUF models) | Operational |
| Web Chat Interface | OpenWebUI | Operational |
| Workflow Automation | n8n | Operational |
| AI-Assisted Development | Claude Code + n8n-mcp | Operational |
| Media Processing | FFmpeg container | Operational |
| Local Development | SSH + n8n-mcp integration | Operational |
| Karaoke Pipeline | yt-dlp + Demucs + FFmpeg + n8n | Operational |
| 6-Stem Audio Separation | Demucs htdemucs_6s (CPU) | Operational |
| Karaoke UI | React 19 + Web Audio API | Operational |
| Stem Mixing Player | Real-time 6-channel mixer | Operational |

### Target Environment

| Specification | Value |
|---------------|-------|
| Provider | Hostinger KVM-8 VPS |
| vCPU | 8 cores |
| RAM | 32 GB |
| GPU | None (CPU-only inference) |
| OS | Ubuntu 24.04 LTS |
| Storage | SSD with Docker volumes |

### Why These Choices?

**Hostinger KVM-8**: Best price-to-performance ratio for AI workloads. 32GB RAM enables running 7B-13B parameter models with reasonable context windows. KVM virtualization provides full kernel access for Docker.

**Ubuntu 24.04 LTS**: Long-term support, excellent Docker compatibility, latest security patches.

**CPU-only Inference**: GPU VPS costs 5-10x more. With quantized models (Q4-Q6 GGUF), CPU inference provides acceptable latency for automation workflows.

---

## Platform Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         LOCAL DEVELOPMENT                                │
│                                                                          │
│   ┌───────────────┐    ┌─────────────────────────────────────────────┐  │
│   │  Claude Code  │    │              Repository                      │  │
│   │    (Local)    │    │  ┌─────────┐  ┌─────────┐  ┌─────────────┐  │  │
│   └───────┬───────┘    │  │ skills/ │  │ agents/ │  │ karaoke-ui/ │  │  │
│           │            │  │ (7 dirs)│  │(7 files)│  │ (React app) │  │  │
│           │            │  └─────────┘  └─────────┘  └─────────────┘  │  │
│           │            └─────────────────────────────────────────────┘  │
│           │                                                              │
│           │ SSH: docker exec -i n8n-mcp node dist/mcp/index.js          │
│           │                                                              │
└───────────┼──────────────────────────────────────────────────────────────┘
            │
            ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                        VPS (Hostinger KVM-8)                             │
│                                                                          │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │                       NGINX (Port 80/443)                        │   │
│   │                 Let's Encrypt SSL + Reverse Proxy                │   │
│   └───────────────────────────────┬─────────────────────────────────┘   │
│                                   │                                      │
│     ┌─────────────┬───────────────┼───────────────┬─────────────┐       │
│     │             │               │               │             │        │
│     ▼             ▼               ▼               ▼             ▼        │
│  ┌────────┐  ┌─────────┐   ┌───────────┐  ┌───────────┐  ┌─────────┐   │
│  │Karaoke │  │OpenWebUI│   │    n8n    │  │  n8n-mcp  │  │Airtable │   │
│  │   UI   │  │  :3000  │   │   :5678   │  │  (stdio)  │  │  (SaaS) │   │
│  │ (SPA)  │  │ Chat UI │   │ Workflows │  │Claude Code│  │ Library │   │
│  └────┬───┘  └────┬────┘   └─────┬─────┘  └───────────┘  └────┬────┘   │
│       │           │              │                             │        │
│       │           └──────┬───────┘                             │        │
│       │                  ▼                                     │        │
│       │          ┌─────────────┐                               │        │
│       │          │   Ollama    │                               │        │
│       │          │ (Internal)  │                               │        │
│       │          │ Port 11434  │                               │        │
│       │          └─────────────┘                               │        │
│       │                                                        │        │
│       │    ┌────────────────────────────────────────────────┐  │        │
│       │    │           Processing Containers                │  │        │
│       │    │   ┌────────┐   ┌────────┐   ┌────────┐        │  │        │
│       │    │   │ FFmpeg │   │ yt-dlp │   │ Demucs │        │  │        │
│       │    │   └────────┘   └────────┘   └────────┘        │  │        │
│       │    └────────────────────────────────────────────────┘  │        │
│       │                          │                             │        │
│       └──────────────────────────┼─────────────────────────────┘        │
│                                  ▼                                       │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │  /var/www/karaoke/                                                  │ │
│  │  ├── index.html (Karaoke UI SPA)                                   │ │
│  │  └── videos/{slug}/ (video.mp4 + 6 stems + stems.json)             │ │
│  └────────────────────────────────────────────────────────────────────┘ │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### Data Flow

| Flow | Path |
|------|------|
| Chat Request | User → NGINX → OpenWebUI → Ollama → Response |
| Workflow Execution | Trigger → n8n → Ollama (optional) → Output |
| Media Processing | n8n → FFmpeg → /videos → n8n |
| Local Claude Code | SSH → n8n-mcp → n8n API → Workflow CRUD |
| Remote Claude Code | VPS → docker exec → n8n-mcp → n8n API |
| Karaoke Pipeline | Webhook → yt-dlp → Demucs → FFmpeg → /var/www/karaoke |
| Karaoke Playback | UI → /api/ → n8n → Airtable → Track List |
| Stem Mixing | UI → Web Audio API → 6 GainNodes → Speakers |
| Job Submission | UI → /api/karaoke-submit → n8n → Pipeline → Airtable |

### Volume Strategy

| Volume | Purpose | Backup Priority |
|--------|---------|-----------------|
| `ollama_data` | Model weights, configs | Medium (re-downloadable) |
| `openwebui_data` | Chat history, users | High |
| `n8n_data` | Workflows, credentials | Critical |
| `/root/videos` | Media files, job workspace | As needed |
| `/var/www/karaoke` | Published karaoke assets | Medium (regenerable) |

---

## Infrastructure Decisions

### Decision 1: Containerized Everything

**Choice**: Docker Compose for all services

**Rationale**:
- Reproducible deployments across environments
- Isolated dependencies (no version conflicts)
- Easy backup/restore via volumes
- Rolling updates without downtime
- Single `docker compose up -d` deployment

**Trade-offs**:
- Slight overhead vs bare metal
- Requires Docker knowledge
- Volume management complexity

### Decision 2: Internal Service Mesh

**Choice**: Ollama runs internal-only (no external port)

**Rationale**:
- Security: LLM API not exposed to internet
- Performance: No TLS overhead for internal calls
- Simplicity: Services communicate via Docker network DNS

**Implementation**:
```yaml
ollama:
  image: ollama/ollama:latest
  # No ports: exposed - security best practice
```

### Decision 3: SSH-Based Local Development

**Choice**: Local Claude Code connects via SSH to VPS n8n-mcp container

**Alternatives Considered**:
- SSH tunnel + npx locally: More complex, requires tunnel management
- Direct API exposure: Security risk, exposes n8n API
- VPS-only development: Requires SSH for all Claude Code work

**Rationale**:
- Single terminal workflow (no separate tunnel)
- Uses existing n8n-mcp container
- SSH encrypts all traffic
- Same functionality as remote development
- Skills and agents stored in repo for reproducibility

**Implementation**:
```json
{
  "mcpServers": {
    "n8n-mcp": {
      "command": "ssh",
      "args": [
        "-o", "StrictHostKeyChecking=accept-new",
        "-o", "BatchMode=yes",
        "-o", "ConnectTimeout=10",
        "root@VPS_IP",
        "docker", "exec", "-i", "n8n-mcp", "node", "dist/mcp/index.js"
      ]
    }
  }
}
```

### Decision 4: NGINX Reverse Proxy

**Choice**: NGINX with Let's Encrypt SSL

**Alternatives Considered**:
- Traefik: More complex, overkill for 2 services
- Caddy: Less battle-tested
- Direct port exposure: No HTTPS

**Rationale**:
- Industry standard, extensive documentation
- Automatic certificate renewal via certbot
- WebSocket support for n8n real-time features

### Decision 5: Persistent Model Storage

**Choice**: Named Docker volume for Ollama models

**Rationale**:
- Models survive container recreation
- No re-download after updates
- Backup-friendly
- Better than bind mount (portable paths)

### Decision 6: Docker Secrets

**Choice**: Docker secrets for sensitive data

**Rationale**:
- Secrets not visible in `docker inspect`
- Not exposed in container environment
- File-based (easy rotation)
- Better than environment variables

### Decision 7: Health Checks

**Choice**: Native health checks for all services

**Key Learning**: Ollama's container doesn't include `curl`. Use native binary:
```yaml
# Wrong - curl not available
healthcheck:
  test: ["CMD", "curl", "-f", "http://localhost:11434/api/tags"]

# Correct - use ollama binary
healthcheck:
  test: ["CMD", "ollama", "list"]
```

---

## Build Process

### Phase 1: VPS Preparation

```bash
# Update system
apt-get update && apt-get upgrade -y

# Install Docker
curl -fsSL https://get.docker.com | sh
docker --version
docker compose version

# Install NGINX and Certbot
apt-get install -y nginx certbot python3-certbot-nginx

# Create directories
mkdir -p /root/videos && chmod 755 /root/videos
mkdir -p /root/n8n-workflow-builder
```

### Phase 2: Service Deployment

```bash
# Clone repository to VPS
git clone <repository-url> /root/Hostinger
cd /root/Hostinger

# Configure environment
cp env.example .env
nano .env  # Add your values

# Generate secrets
openssl rand -hex 32 > webui_secret.key
chmod 600 webui_secret.key

# Deploy services
docker compose pull
docker compose up -d

# Verify
docker compose ps
```

### Phase 3: SSL Configuration

```bash
# Create NGINX configs for each domain
# (see Service Configuration section)

# Obtain certificates
certbot --nginx -d n8n.1215group.com --non-interactive --agree-tos --email your@email.com --redirect
certbot --nginx -d openwebui.1215group.com --non-interactive --agree-tos --email your@email.com --redirect
```

### Phase 4: Model Setup

```bash
# Pull models based on RAM availability
docker exec ollama ollama pull llama3.2:3b    # ~2GB, fast
docker exec ollama ollama pull mistral:7b     # ~4GB, balanced

# Verify
docker exec ollama ollama list
```

### Phase 5: n8n Configuration

1. Access https://n8n.1215group.com
2. Create admin account
3. Settings → API → Create API Key
4. Add API key to `.env` as `N8N_API_KEY`
5. Restart n8n-mcp: `docker compose restart n8n-mcp`

---

## Local Development Setup

### What Was Set Up

Local Claude Code connected to remote n8n via SSH, with skills and agents stored in the repository for reproducibility.

### Files Created

| File | Purpose |
|------|---------|
| `.mcp.json` | MCP server config (SSH + docker exec) |
| `skills/` (7 directories) | n8n expert skills |
| `.claude/agents/` (7 files) | Specialized n8n agents |
| `docs/N8N_MCP_LOCAL_SETUP.md` | Setup documentation |

### MCP Configuration

```json
{
  "mcpServers": {
    "n8n-mcp": {
      "command": "ssh",
      "args": [
        "-o", "StrictHostKeyChecking=accept-new",
        "-o", "BatchMode=yes",
        "-o", "ConnectTimeout=10",
        "root@YOUR_VPS_IP",
        "docker", "exec", "-i", "n8n-mcp", "node", "dist/mcp/index.js"
      ],
      "env": {
        "MCP_MODE": "stdio",
        "LOG_LEVEL": "error",
        "DISABLE_CONSOLE_OUTPUT": "true"
      }
    }
  }
}
```

### Available Skills

| Skill | Files | Purpose |
|-------|-------|---------|
| `n8n-code-javascript` | 6 | JavaScript code node patterns |
| `n8n-code-python` | 6 | Python code node (limited stdlib) |
| `n8n-expression-syntax` | 4 | Expression {{ }} patterns |
| `n8n-mcp-tools-expert` | 5 | MCP tool usage |
| `n8n-node-configuration` | 4 | Node configuration |
| `n8n-validation-expert` | 4 | Validation errors |
| `n8n-workflow-patterns` | 7 | Workflow patterns |

### Available Agents

| Agent | Purpose |
|-------|---------|
| `n8n-workflow-builder` | Build complete workflows |
| `n8n-workflow-architect` | Design architecture |
| `n8n-workflow-debugger` | Debug issues |
| `n8n-workflow-explorer` | Explore workflows |
| `n8n-mcp-tester` | Test MCP tools |
| `n8n-webhook-tester` | Test webhooks |
| `api-integration-researcher` | Research APIs |

### Usage

```bash
# Start Claude Code locally (from repo root)
cd /path/to/Hostinger
claude

# Verify MCP connection
/mcp
# Should show n8n-mcp as connected

# Example: List workflows
# Ask Claude: "List all n8n workflows"
```

---

## Source of Truth & Development Flow

### Source of Truth Convention

**Git Repository is Source of Truth for:**

| File/Directory | Deployed to VPS | Notes |
|----------------|-----------------|-------|
| `docker-compose.yml` | Yes | Service definitions |
| `Scripts/` | Yes | Automation scripts |
| `skills/` | Yes | Claude Code skills |
| `.claude/agents/` | Yes | Specialized agents |
| `docs/` | Optional | Documentation |
| `n8n-workflows/` | Optional | Workflow examples |
| `env.example` | Yes | Template only |
| `.mcp.json.example` | Yes | Template only |

**VPS is Source of Truth for:**

| Item | Notes |
|------|-------|
| `.env` | Live secrets - never in git |
| `webui_secret.key` | Docker secret file |
| Docker volumes (`*_data`) | Runtime data |
| `/root/videos/` | Media storage |
| SSL certificates | Managed by certbot |

### Development Workflow (Remote-First)

The recommended workflow is to edit directly on the VPS via VS Code Remote-SSH:

```mermaid
flowchart LR
    subgraph Local["Local Machine"]
        VS[VS Code<br/>Remote-SSH]
    end

    subgraph VPS["VPS (/root/)"]
        Edit[Edit Files]
        Test[docker compose up -d]
        Commit[git commit & push]
    end

    subgraph GitHub["GitHub"]
        Repo[(Repository)]
    end

    VS -->|SSH| Edit
    Edit --> Test
    Test --> Commit
    Commit -->|push| Repo
    Repo -->|pull| Edit
```

**Daily Workflow Sequence:**

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant VPS as VPS (/root/)
    participant Docker as Docker Services
    participant Git as GitHub

    Dev->>VPS: SSH connect (VS Code Remote-SSH)
    Dev->>VPS: ./Scripts/dev-start.sh
    VPS-->>Dev: Show service status

    loop Development Cycle
        Dev->>VPS: Edit files
        Dev->>Docker: docker compose up -d
        Docker-->>Dev: Services restart
        Dev->>Docker: docker compose logs -f
        Docker-->>Dev: Verify changes
    end

    Dev->>VPS: git add . && git commit
    Dev->>Git: git push
    Git-->>VPS: Changes stored
```

**Quick Start:**

```bash
# 1. Start development session (on VPS)
/root/Scripts/dev-start.sh

# 2. Make changes to files

# 3. Test changes
docker compose up -d
docker compose logs -f <service>

# 4. Commit and push
git add .
git commit -m "Description of changes"
git push
```

### Helper Scripts

| Script | Purpose | Usage |
|--------|---------|-------|
| `/root/Scripts/dev-start.sh` | Initialize dev session | `/root/Scripts/dev-start.sh` |
| `/root/Scripts/backup.sh` | Backup Docker volumes | `/root/Scripts/backup.sh` |

### Backup Automation

```mermaid
flowchart TD
    subgraph Cron["Cron (Daily 3 AM)"]
        Trigger[backup.sh triggered]
    end

    subgraph Backup["Backup Process"]
        Stop[Stop n8n & OpenWebUI]
        N8N[Backup root_n8n_data]
        WebUI[Backup root_openwebui_data]
        Start[Restart services]
        Cleanup[Delete backups > 7 days]
    end

    subgraph Storage["/root/backups/"]
        Files[(tar.gz archives)]
    end

    Trigger --> Stop
    Stop --> N8N
    N8N --> WebUI
    WebUI --> Start
    Start --> Cleanup
    N8N --> Files
    WebUI --> Files
```

**Configuration:**

| Setting | Value | Override |
|---------|-------|----------|
| Backup directory | `/root/backups/` | `BACKUP_DIR` env var |
| Retention | 7 days | `RETENTION_DAYS` env var |
| Schedule | 3:00 AM daily | Edit crontab |

```bash
# View current cron jobs
crontab -l

# Manual backup (with service stop)
/root/Scripts/backup.sh

# Quick backup (no service stop - may have inconsistent data)
/root/Scripts/backup.sh --no-stop
```

### Branching & Release Strategy

```mermaid
gitGraph
    commit id: "initial"
    branch feature/new-feature
    commit id: "feature work"
    commit id: "more work"
    checkout main
    merge feature/new-feature id: "merge feature"
    commit id: "deploy to VPS" tag: "prod-2025-01-01.1"
    branch fix/hotfix
    commit id: "fix bug"
    checkout main
    merge fix/hotfix id: "merge fix"
    commit id: "deploy fix" tag: "prod-2025-01-01.2"
```

| Branch | Purpose | Deploys To |
|--------|---------|------------|
| `main` | Production | VPS |
| `feature/*` | New features | Local only |
| `fix/*` | Bug fixes | Local only |

**Release Tags:**

```bash
# Create release tag after stable deploy
git tag -a prod-2025-01-01.1 -m "Production release"
git push origin prod-2025-01-01.1

# Rollback to previous release
git checkout prod-2025-01-01.1
docker compose up -d
```

---

## Service Configuration

### Ollama

```yaml
ollama:
  image: ollama/ollama:latest
  container_name: ollama
  restart: unless-stopped
  volumes:
    - ollama_data:/root/.ollama
  environment:
    - OLLAMA_HOST=${OLLAMA_HOST:-0.0.0.0}
  healthcheck:
    test: ["CMD", "ollama", "list"]
    interval: 30s
    timeout: 10s
    retries: 5
```

**Key Settings**:
- `OLLAMA_HOST=0.0.0.0`: Listen on all interfaces
- Volume at `/root/.ollama`: Persists models
- Health check uses native `ollama list`

### OpenWebUI

```yaml
openwebui:
  image: ghcr.io/open-webui/open-webui:latest
  container_name: open-webui
  restart: unless-stopped
  ports:
    - "3000:8080"
  volumes:
    - openwebui_data:/app/backend/data
  environment:
    OLLAMA_BASE_URL: http://ollama:11434
    WEBUI_SECRET_KEY_FILE: /run/secrets/webui_secret
  secrets:
    - webui_secret
  depends_on:
    ollama:
      condition: service_healthy
```

### n8n

```yaml
n8n:
  image: docker.n8n.io/n8nio/n8n
  container_name: n8n
  restart: unless-stopped
  ports:
    - "5678:5678"
  environment:
    - N8N_SECURE_COOKIE=true
    - N8N_RUNNERS_ENABLED=true
    - OLLAMA_HOST=http://ollama:11434
  volumes:
    - n8n_data:/home/node/.n8n
    - /root/videos:/files/videos
  depends_on:
    ollama:
      condition: service_healthy
```

### n8n-mcp

```yaml
n8n-mcp:
  image: ghcr.io/czlonkowski/n8n-mcp:latest
  container_name: n8n-mcp
  restart: unless-stopped
  environment:
    - N8N_API_URL=http://n8n:5678/api/v1
    - N8N_API_KEY=${N8N_API_KEY}
    - MCP_MODE=stdio
    - LOG_LEVEL=error
    - DISABLE_CONSOLE_OUTPUT=true
  entrypoint: ["tail", "-f", "/dev/null"]
  depends_on:
    - n8n
```

**Key Settings**:
- `entrypoint`: Keep container alive for `docker exec`
- Invoked via: `docker exec -i n8n-mcp node dist/mcp/index.js`

### NGINX Configuration

```nginx
# /etc/nginx/sites-available/n8n.1215group.com
server {
    listen 80;
    server_name n8n.1215group.com;

    location / {
        proxy_pass http://127.0.0.1:5678;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 86400;
        proxy_buffering off;
    }
}
```

---

## Security Implementation

### Network Security

| Service | External | Internal | Reason |
|---------|----------|----------|--------|
| NGINX | 80, 443 | - | Public entry point |
| OpenWebUI | - | 3000 | Via NGINX only |
| n8n | - | 5678 | Via NGINX only |
| Ollama | - | 11434 | Internal only |
| n8n-mcp | - | stdio | No network |
| FFmpeg | - | - | No network |

### HTTPS Enforcement

- All HTTP traffic redirects to HTTPS
- HSTS headers enabled by certbot
- TLS 1.2+ only

### Secret Handling

| Secret | Storage | Access |
|--------|---------|--------|
| WebUI auth key | Docker secret | File mount |
| n8n API key | .env file | Environment |
| SSL certificates | /etc/letsencrypt | NGINX |

---

## Current Status

### Operational Services

| Service | Status | Health | URL |
|---------|--------|--------|-----|
| Ollama | Running | Healthy | Internal:11434 |
| OpenWebUI | Running | Healthy | https://openwebui.1215group.com |
| n8n | Running | Healthy | https://n8n.1215group.com |
| n8n-mcp | Running | Ready (stdio) | Docker exec |
| FFmpeg | Running | Ready (utility) | Container |
| yt-dlp | Running | Ready (utility) | Container |
| Demucs | Running | Ready (utility) | Container |
| NGINX | Running | Serving SSL | :80/:443 |
| Karaoke UI | Deployed | React SPA | https://karaoke.1215group.com |
| Airtable | Operational | KaraokeLibrary table | Base: appxpg9NIjFsplDAH |

> **Note:** For detailed frontend implementation status, see [apps/karaoke-ui/IMPLEMENTATION_STATUS.md](apps/karaoke-ui/IMPLEMENTATION_STATUS.md).

### Local Development

| Component | Status |
|-----------|--------|
| `.mcp.json` | Configured (n8n-mcp + airtable) |
| Skills (7) | Copied and symlinked |
| Agents (7) | Copied |
| SSH connectivity | Verified |
| MCP tools | 21+ tools available |
| Airtable MCP | Configured and working |

### Karaoke Workflows

| ID | Name | Status | Endpoint | Notes |
|----|------|--------|----------|-------|
| xJkzodqaNg0i7r5u | Karaoke Pipeline | Active | POST /webhook/karaoke-submit | Dual-input: YouTube URL or local path |
| l78vGWR774qfcbCj | Karaoke Library API | Active | GET /webhook/karaoke-library | Returns tracks with ProcessingStatus=ready |
| SJI42vbfkoOj17C4 | Job Status API | Active | GET /webhook/jobs?jobId=xxx | Polls Airtable for job status |

### Karaoke Pipeline Nodes (21 nodes)

| Node | Type | Purpose |
|------|------|---------|
| Webhook: Karaoke Submit | Trigger | Accepts `{ "source": "..." }` |
| Generate Job ID | Code | Detects sourceType (youtube/local) |
| Create Job Directories | Execute | Creates job workspace |
| Source Router | IF | Routes based on sourceType |
| Get YouTube Metadata | Execute | yt-dlp -J for YouTube |
| Get Local Metadata | Execute | ffprobe for local files |
| Parse Metadata | Code | Parses yt-dlp JSON |
| Parse Local Metadata | Code | Parses ffprobe JSON |
| Download Video | Execute | yt-dlp download |
| Copy Local Source | Execute | Copies local file to job dir |
| Unified Metadata | Code | Merges both paths |
| Demucs Stem Split | Execute | 6-stem separation |
| Create Publish Dir | Execute | Creates /var/www/karaoke/videos/{slug} |
| Extract Video-Only | Execute | Strips audio from video |
| Encode Stems to AAC | Execute | Converts WAV → AAC |
| Generate stems.json | Code | Creates manifest |
| Write stems.json | Execute | Writes manifest file |
| Publish Assets | Execute | Copies to public dir |
| Cleanup | Execute | Removes job workspace |
| Error Trigger | Trigger | Catches pipeline errors |
| Log Error | Code | Formats error info |

### Airtable Integration

| Component | Status | Details |
|-----------|--------|---------|
| KaraokeLibrary Table | Created | Base: appxpg9NIjFsplDAH, Table: tbl938vOmNXD5iDx3 |
| n8n Airtable Credentials | Configured | Credential ID: B79RpcfDQW2MdPtH |
| Library API | Working | Returns tracks with ProcessingStatus=ready |
| Job Status API | Working | Looks up by JobID field |

### KaraokeLibrary Table Schema

| Field | Type | Description |
|-------|------|-------------|
| Title | singleLineText | Track title from YouTube |
| Artist | singleLineText | Artist name (parsed) |
| Slug | singleLineText | URL-safe identifier |
| Duration | number | Duration in seconds |
| ProcessingStatus | singleSelect | pending/downloading/extracting/splitting/encoding/ready/failed |
| JobID | singleLineText | n8n execution ID for tracking |
| SourceURL | url | Original YouTube URL |
| PublicURL | url | URL to published assets |

### Other Workflows

| ID | Name | Status | Description |
|----|------|--------|-------------|
| 1bfdtuoRMk7dhabt | Build Document RAG System | Inactive | Kimi-K2, Gemini Embeddings, Qdrant |
| USe8ZT86Qc1vd7rL | OpenWebUI Ollama Chat | Active | Chat integration |

---

## Next Steps

### Completed (Karaoke Pipeline)

- [x] **Create Airtable KaraokeLibrary table** - Created with ProcessingStatus field
- [x] Activate karaoke-library-api workflow (ID: l78vGWR774qfcbCj)
- [x] Activate job-status-api workflow (ID: SJI42vbfkoOj17C4)
- [x] Configure n8n Airtable credentials (ID: B79RpcfDQW2MdPtH)
- [x] Fix webhook registration issues (typeVersion 2.1 required)
- [x] Fix Airtable field access in Code nodes (direct access, not nested)
- [x] **Local MP4 File Ingestion** - Dual-input source detection (YouTube/local)
- [x] n8n Source Router (IF node) for path-based routing
- [x] ffprobe metadata extraction for local files
- [x] Unified Metadata merge point for both paths
- [x] Frontend deployed at https://karaoke.1215group.com

### Immediate (Testing & Validation)

- [ ] **End-to-end test with audio**: Use MP4 with audio track for full pipeline test
- [ ] Update karaoke-pipeline to write to Airtable on status changes
- [ ] Test job status polling in AddSourceModal
- [ ] Add Airtable record creation after successful pipeline completion

### Short-term Improvements

- [ ] Add more LLM models (mistral:7b, codellama)
- [ ] Add thumbnail generation to karaoke pipeline
- [ ] Add error handling to karaoke-pipeline for failed jobs
- [ ] Implement Airtable status updates at each pipeline stage
- [ ] Add browser-based file upload (nginx client_max_body_size 500MB)

### Medium-term Enhancements

- [ ] Add monitoring (Prometheus + Grafana)
- [ ] Configure firewall (ufw) rules
- [ ] Add rate limiting at NGINX
- [ ] Set up log rotation
- [ ] Add queue management for karaoke processing jobs

### Long-term Goals

- [ ] Multi-model orchestration
- [ ] Workflow templates library
- [ ] Integration with external APIs
- [ ] Performance optimization
- [ ] Lyrics display integration for karaoke

### Known Issues / Persistent Problems

| Issue | Status | Workaround |
|-------|--------|------------|
| Webhook typeVersion must be 2.1 | Resolved | Always use typeVersion: 2.1 for webhook nodes |
| Airtable node returns flat JSON | Resolved | Access fields directly (item.json.Title, not item.json.fields.Title) |
| alwaysOutputData required | Resolved | Set alwaysOutputData: true on Airtable nodes for empty result handling |
| n8n-mcp can't activate workflows | Open | Use direct n8n API: POST /api/v1/workflows/{id}/activate |

---

## Troubleshooting

### SSH Connection Fails

```bash
# Test SSH directly
ssh root@$VPS_HOST 'echo OK'

# Check SSH key
ssh-add -l

# Verbose connection
ssh -v root@$VPS_HOST
```

### MCP Tools Timeout

```bash
# Increase timeout in .mcp.json
# Change ConnectTimeout=10 to ConnectTimeout=30

# Or set environment variable
MCP_TIMEOUT=30000 claude
```

### n8n-mcp Container Not Running

```bash
ssh root@$VPS_HOST 'docker compose restart n8n-mcp'
ssh root@$VPS_HOST 'docker logs n8n-mcp --tail 20'
```

### Ollama Health Check Failure

**Symptom**: `container ollama is unhealthy`

**Solution**: Use native binary, not curl
```yaml
healthcheck:
  test: ["CMD", "ollama", "list"]
```

### OpenWebUI Login Loss

**Symptom**: Users logged out after restart

**Solution**: Ensure `WEBUI_SECRET_KEY_FILE` is set and secret file exists

### SSL Certificate Issues

```bash
# Test renewal
certbot renew --dry-run

# Force renewal
certbot renew --force-renewal

# Check timer
systemctl status certbot.timer
```

### Skills Not Loading

```bash
# Verify symlinks
ls -la ~/.claude/skills/

# Check skill structure
cat skills/n8n-code-javascript/SKILL.md
```

### SSH ControlMaster Socket Issues

**Symptom**: MCP connection fails with `mux_client_request_session: session request failed: Session open refused by peer`

**Cause**: Stale SSH ControlMaster socket refusing new sessions

**Solution**:
```bash
# Remove the stale socket (replace with your VPS IP)
rm -f ~/.ssh/control:$VPS_HOST:22:root

# Or remove all control sockets
rm -f ~/.ssh/control*

# Test connection
ssh -o BatchMode=yes root@$VPS_HOST "echo OK"
```

**Prevention**: If using SSH multiplexing in `~/.ssh/config`, periodically clean stale sockets or disable ControlMaster for MCP connections.

### n8n-mcp Container Health Monitoring

The n8n-mcp container uses a custom STDIO-based healthcheck that sends a JSON-RPC initialize request to verify MCP functionality.

**Healthcheck Configuration** (in docker-compose.yml):
```yaml
healthcheck:
  test: ["CMD-SHELL", "echo '{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",...}' | timeout 5 node dist/mcp/index.js | grep -q 'protocolVersion'"]
  interval: 60s
  timeout: 10s
  start_period: 10s
  retries: 3
```

**If container shows "unhealthy"**, verify MCP is actually working:
```bash
# Test MCP manually
ssh root@VPS_IP 'echo "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"protocolVersion\":\"2024-11-05\",\"capabilities\":{},\"clientInfo\":{\"name\":\"test\",\"version\":\"1.0\"}}}" | timeout 5 docker exec -i n8n-mcp node dist/mcp/index.js'
# Should return JSON with "protocolVersion" in response
```

**Note**: The default n8n-mcp Docker image healthcheck uses HTTP (port 3000), which doesn't work in STDIO mode. Our custom healthcheck overrides this.

---

## Change Log

### 2026-01-01 - Local MP4 Pipeline End-to-End Test Success

**Goal**: Fix permissions issue preventing n8n from publishing to `/var/www/karaoke/videos/` and complete end-to-end test with a real audio file.

**Background**: The Local MP4 ingestion pipeline was failing at the "Create Publish Directory" step with "Permission denied" because `/var/www/karaoke/videos/` was owned by root but n8n runs as user `node` (UID 1000).

**Changes Made**:

1. **Permission Fix**
   ```bash
   chown -R 1000:1000 /var/www/karaoke/videos
   chmod 755 /var/www/karaoke/videos
   ```

2. **End-to-End Test with Van Halen - Panama**
   - Uploaded test file: `/root/videos/van_halen_panama.mp4`
   - Demucs successfully separated 6 stems (77 seconds)
   - FFmpeg encoded all stems to AAC
   - Published to: `https://karaoke.1215group.com/videos/unknown_artist_van_halen_-_panama_official_music_video/`

**Published Assets**:

| File | Size | URL |
|------|------|-----|
| video.mp4 | 13.5 MB | `/videos/unknown_artist_van_halen_-_panama_official_music_video/video.mp4` |
| vocals.m4a | 5.4 MB | `/videos/unknown_artist_van_halen_-_panama_official_music_video/vocals.m4a` |
| drums.m4a | 5.5 MB | `/videos/unknown_artist_van_halen_-_panama_official_music_video/drums.m4a` |
| bass.m4a | 5.5 MB | `/videos/unknown_artist_van_halen_-_panama_official_music_video/bass.m4a` |
| guitar.m4a | 5.3 MB | `/videos/unknown_artist_van_halen_-_panama_official_music_video/guitar.m4a` |
| piano.m4a | 5.3 MB | `/videos/unknown_artist_van_halen_-_panama_official_music_video/piano.m4a` |
| other.m4a | 5.2 MB | `/videos/unknown_artist_van_halen_-_panama_official_music_video/other.m4a` |
| stems.json | 739 B | `/videos/unknown_artist_van_halen_-_panama_official_music_video/stems.json` |

**Lessons Learned**:

| Issue | Root Cause | Solution |
|-------|------------|----------|
| "Permission denied" at Create Publish Directory | `/var/www/karaoke/videos/` owned by root, n8n runs as node (UID 1000) | `chown -R 1000:1000 /var/www/karaoke/videos` |
| n8n container volume mapping | Host `/var/www/karaoke` → Container `/files/karaoke` | Verify with `docker inspect n8n --format "{{json .Mounts}}"` |

**Status**: ✅ Complete. Local MP4 ingestion tested end-to-end with real audio. 6-stem separation and publishing verified.

---

### 2026-01-01 - Local MP4 File Ingestion

**Goal**: Add support for local MP4 file ingestion alongside YouTube URLs, using a single input box that accepts both formats with n8n routing accordingly.

**Background**: YouTube bot detection was blocking downloads. Users needed ability to process videos already present on the VPS without relying on yt-dlp for every source.

**Architecture Decision**: Single input field detects source type (URL vs path) and routes to appropriate processing branch. Both branches merge into the unified Demucs/FFmpeg pipeline.

**Changes Made**:

1. **Frontend Updates** (`apps/karaoke-ui/`)

   | File | Changes |
   |------|---------|
   | `src/components/source/AddSourceModal.tsx` | Changed input `type="url"` → `type="text"`, updated placeholder |
   | `src/lib/api.ts` | Changed `submitSource(url)` → `submitSource(source)` parameter |

2. **n8n Workflow Updates** (Karaoke Pipeline - `xJkzodqaNg0i7r5u`)

   | Node | Purpose |
   |------|---------|
   | `Generate Job ID` | Added source type detection (youtube/local/unknown) |
   | `Source Router` | IF node routing: local → ffprobe path, else → yt-dlp path |
   | `Get Local Metadata` | `docker exec ffmpeg ffprobe` for local file metadata |
   | `Parse Local Metadata` | Extract title/artist/duration from ffprobe JSON |
   | `Copy Local Source` | Copy local file to job directory |
   | `Unified Metadata` | Merge point for both paths before Demucs |

3. **Path Mappings for Local Files**

   | Container | Mount | Host Path |
   |-----------|-------|-----------|
   | ffmpeg | `/videos` | `/root/videos` |
   | demucs | `/data` | `/root/videos` |
   | n8n | `/files/videos` | `/root/videos` |

**Source Detection Logic**:
```javascript
const isYouTube = source.includes('youtube.com') || source.includes('youtu.be');
const isLocalPath = source.startsWith('/');
```

**Processing Flow**:
```
User Input
    │
    ├── YouTube URL ──→ yt-dlp (download) ──→ Parse Metadata ──┐
    │                                                          │
    └── Local Path ───→ ffprobe (metadata) ──→ Copy File ──────┤
                                                               │
                                                               ▼
                                              ┌────────────────────────────┐
                                              │   Unified Metadata         │
                                              │   → Demucs (6-stem split)  │
                                              │   → FFmpeg (WAV → AAC)     │
                                              │   → Publish to /var/www    │
                                              └────────────────────────────┘
```

**Lessons Learned**:

| Issue | Root Cause | Solution |
|-------|------------|----------|
| n8n IF node connections malformed | Partial updates created wrong connection types (`"type": "0"` instead of `"type": "main"`) | Use full workflow update with complete nodes + connections arrays |
| Merge node blocking execution | `chooseBranch` mode waits for both inputs | Remove Merge node, connect both paths directly to Unified Metadata |
| Test file failed at Demucs | Test video had no audio track | Use test files with actual audio for Demucs testing |
| n8n partial update connection format | `sourceOutput` and `targetInput` expect strings, not numbers | Pass indices as strings: `"0"` not `0` |

**n8n API vs MCP Tool Insights**:

| Scenario | Recommended Approach |
|----------|---------------------|
| Simple node operations | MCP `n8n_update_partial_workflow` |
| Complex connection updates | Full workflow update via `n8n_update_full_workflow` |
| IF/Switch node routing | Verify connections use `"main"` array format with proper indices |
| Debug connection issues | `n8n_get_workflow` with `mode='structure'` to inspect current connections |

**Files Modified**:

| File | Description |
|------|-------------|
| `apps/karaoke-ui/src/components/source/AddSourceModal.tsx` | Dual input support |
| `apps/karaoke-ui/src/lib/api.ts` | `source` parameter (was `url`) |
| `apps/karaoke-ui/README.md` | Updated architecture and flow diagrams |
| n8n workflow `xJkzodqaNg0i7r5u` | Added Source Router + local file branch |

**Testing**:

```bash
# YouTube URL (may be blocked by bot detection)
curl -X POST "https://n8n.1215group.com/webhook/karaoke-submit" \
  -H "Content-Type: application/json" \
  -d '{"source": "https://youtube.com/watch?v=VIDEO_ID"}'

# Local VPS file (bypasses YouTube)
curl -X POST "https://n8n.1215group.com/webhook/karaoke-submit" \
  -H "Content-Type: application/json" \
  -d '{"source": "/root/videos/your_song.mp4"}'
```

**Status**: ✅ Complete. Both YouTube and local file ingestion paths are operational. UI deployed at https://karaoke.1215group.com

---

### 2026-01-01 - Airtable Integration Complete

**Goal**: Complete the Airtable MCP integration for the Karaoke Pipeline, enabling the Library API and Job Status API endpoints.

**Background**: The Karaoke UI required backend APIs to fetch tracks from a database and poll job status. The plan was to use Airtable as the track library database, with n8n workflows providing the API endpoints.

**Changes Made**:

1. **KaraokeLibrary Table Created** (Airtable MCP)
   - Base: `appxpg9NIjFsplDAH`
   - Table ID: `tbl938vOmNXD5iDx3`
   - Added fields: Title, Artist, Slug, Duration, ProcessingStatus, JobID, SourceURL, PublicURL
   - Note: Used "ProcessingStatus" instead of "Status" due to Airtable API limitations on updating singleSelect choices

2. **Karaoke Library API Workflow** (ID: `l78vGWR774qfcbCj`)
   - Endpoint: GET `/webhook/karaoke-library`
   - Returns all tracks from Airtable KaraokeLibrary table
   - Fixed: Code node field access (direct `item.json.Title` not nested `item.json.fields.Title`)

3. **Job Status API Workflow** (ID: `SJI42vbfkoOj17C4`)
   - Endpoint: GET `/webhook/jobs?jobId=xxx`
   - Looks up JobID in Airtable, returns processing status
   - Fixed: Webhook typeVersion 2.1 required for registration
   - Fixed: `alwaysOutputData: true` for empty result handling

4. **n8n Airtable Credentials**
   - Credential ID: `B79RpcfDQW2MdPtH`
   - Configured manually in n8n UI (not via MCP)

**Technical Lessons Learned**:

| Issue | Root Cause | Solution |
|-------|------------|----------|
| Webhook not registering | typeVersion: 2 doesn't work | Use typeVersion: 2.1 for all webhook nodes |
| Empty fields in response | Accessing `fields.Title` | Airtable node returns flat JSON - use `Title` directly |
| 404 on not-found jobs | Airtable returns empty array, workflow stops | Set `alwaysOutputData: true` on Airtable node |
| Can't activate via MCP | n8n_update_partial_workflow lacks "enable" op | Use direct API: POST /api/v1/workflows/{id}/activate |

**Files Modified**:

| File | Changes |
|------|---------|
| `n8n-workflows/karaoke-library-api.json` | Updated with working configuration |
| `n8n-workflows/job-status-api.json` | Updated with working configuration, new ID |

**Verification**:

```bash
# Library API
curl -s "https://karaoke.1215group.com/api/karaoke-library" | jq
# Returns: { "tracks": [...], "total": N }

# Job Status API (found)
curl -s "https://karaoke.1215group.com/api/jobs?jobId=job-12345" | jq
# Returns: { "jobId": "...", "status": "ready", "title": "...", ... }

# Job Status API (not found)
curl -s "https://karaoke.1215group.com/api/jobs?jobId=nonexistent" | jq
# Returns: { "jobId": "...", "status": "not_found", "message": "..." }
```

**Status**: Library and Job Status APIs are fully operational. Karaoke UI can now fetch tracks and poll job status.

---

### 2025-12-31 - Karaoke UI: Full Pipeline Integration

**Goal**: Integrate the karaoke-ui React frontend with the n8n processing pipeline and Airtable library to create a fully functional stem-mixing karaoke player.

**Background**: The karaoke-ui was built with UI components (PlayerShell, MixerDrawer, LibraryDrawer, AddSourceModal) but had critical gaps:
- Audio engine disconnected from UI (mixer sliders did nothing)
- Mock API with hardcoded test data
- No job processing progress tracking
- Type mismatches between store and shared types

**Architecture Implemented**:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Karaoke UI                                      │
│                                                                              │
│   ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
│   │   PlayerShell   │    │   MixerDrawer   │    │  LibraryDrawer  │        │
│   │   (Video +      │    │   (6 Faders)    │    │   (Track List)  │        │
│   │   Transport)    │    │                 │    │                 │        │
│   └────────┬────────┘    └────────┬────────┘    └────────┬────────┘        │
│            │                      │                      │                  │
│            └──────────────────────┼──────────────────────┘                  │
│                                   │                                          │
│                         ┌─────────┴─────────┐                                │
│                         │   Zustand Store   │◄──── Persisted gains/volume   │
│                         └─────────┬─────────┘                                │
│                                   │                                          │
│            ┌──────────────────────┼──────────────────────┐                  │
│            │                      │                      │                  │
│   ┌────────┴────────┐   ┌────────┴────────┐   ┌────────┴────────┐         │
│   │  useAudioSync   │   │  audioManager   │   │    API Layer    │         │
│   │  (Sync Hook)    │   │  (Web Audio)    │   │  (n8n Webhooks) │         │
│   └─────────────────┘   └─────────────────┘   └─────────────────┘         │
│            │                      │                      │                  │
│            │                      │                      │                  │
│            ▼                      ▼                      ▼                  │
│   Video ←→ Audio Sync     6 GainNodes        /api/karaoke-library          │
│   (Drift correction)      (dB → Linear)      /api/karaoke-submit           │
│                                              /api/jobs?jobId=xxx           │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Files Created/Modified**:

| File | Action | Description |
|------|--------|-------------|
| `apps/karaoke-ui/src/hooks/useAudioSync.ts` | Created | Video-audio synchronization hook |
| `apps/karaoke-ui/src/stores/useStore.ts` | Modified | Consolidated types, added manifest/activeJob state |
| `apps/karaoke-ui/src/components/mixer/MixerDrawer.tsx` | Modified | Wired to audioManager.setGain() |
| `apps/karaoke-ui/src/components/player/PlayerShell.tsx` | Modified | Muted video, manifest loading, useAudioSync |
| `apps/karaoke-ui/src/lib/api.ts` | Modified | Real n8n webhook endpoints |
| `apps/karaoke-ui/src/components/source/AddSourceModal.tsx` | Modified | Job polling with progress stepper |
| `apps/karaoke-ui/src/components/library/LibraryDrawer.tsx` | Modified | Real API, error handling, refresh |
| `apps/karaoke-ui/README.md` | Replaced | Comprehensive project documentation |

**n8n Workflows Created**:

| ID | Name | Endpoint | Purpose |
|----|------|----------|---------|
| l78vGWR774qfcbCj | karaoke-library-api | GET /webhook/karaoke-library | List tracks with status=ready |
| DGvIhbW2c4YXVvRB | job-status-api | GET /webhook/jobs?jobId=xxx | Return job processing status |

**Technical Details**:

1. **Audio Engine Wiring**:
   - MixerDrawer now calls `audioManager.setGain(stem, linear)` alongside store update
   - dB to linear conversion: `linear = Math.pow(10, dB / 20)`
   - Range: -12 dB to +6 dB (0.25 to 2.0 linear)

2. **Video-Audio Sync** (useAudioSync hook):
   - Creates 6 GainNodes for each stem
   - Periodic drift correction every 5 seconds
   - Resyncs on seek operations

3. **API Layer**:
   - All endpoints use `/api/` prefix (NGINX proxies to `/webhook/`)
   - Job status uses query param: `/api/jobs?jobId=xxx`
   - Manifest loaded from: `/videos/{slug}/stems.json`

4. **Job Polling**:
   - 3-second polling interval
   - Progress stepper: pending → downloading → extracting → splitting → encoding → ready
   - Auto-close on completion with library refresh prompt

**Deployment**:

```bash
# Build
cd apps/karaoke-ui && npm run build

# Deploy
rsync -avz --delete dist/ root@148.230.95.154:/var/www/karaoke/
```

**Pending User Actions**:

1. **Create Airtable KaraokeLibrary Table** (Base: `appxpg9NIjFsplDAH`):
   | Field | Type |
   |-------|------|
   | Title | Single line text |
   | Artist | Single line text |
   | Slug | Single line text |
   | Duration | Number |
   | Status | Single select (pending/downloading/extracting/splitting/encoding/ready/failed) |
   | JobID | Single line text |
   | SourceURL | URL |
   | PublicURL | URL |

2. **Activate n8n Workflows**:
   - karaoke-library-api (ID: l78vGWR774qfcbCj)
   - job-status-api (ID: DGvIhbW2c4YXVvRB)

**Verification**:

```bash
# Test frontend
curl -I https://karaoke.1215group.com

# Test library API (after Airtable table created)
curl https://karaoke.1215group.com/api/karaoke-library

# Test job submission
curl -X POST https://karaoke.1215group.com/api/karaoke-submit \
  -H "Content-Type: application/json" \
  -d '{"url": "https://youtube.com/watch?v=VIDEO_ID"}'
```

**Status**: Frontend deployed to https://karaoke.1215group.com. Awaiting Airtable table creation for full functionality.

---

### 2026-01-01 - Karaoke Pipeline: 6-Stem Audio Separation

**Goal**: Implement automated pipeline to convert YouTube videos into 6-stem karaoke assets with web-based mixer player.

**Architecture Decision**: Server-side stem publishing instead of browser-based FFmpeg.wasm. Heavy processing happens once on server; browser only handles playback and mixing.

**Components Deployed**:

| Component | Purpose | Location |
|-----------|---------|----------|
| yt-dlp container | YouTube download + metadata | `containers/yt-dlp/Dockerfile` |
| Demucs container | 6-stem separation (htdemucs_6s) | `containers/demucs/Dockerfile` |
| n8n workflow | Orchestration (15 nodes) | `n8n-workflows/karaoke-pipeline.json` |
| Web player | Audio mixer UI | `/var/www/karaoke/` |

**Workflow**: `POST /webhook/karaoke-submit` → yt-dlp (metadata + download) → Demucs (separation) → FFmpeg (encoding) → Publish → Cleanup

---

#### Lessons Learned

**1. yt-dlp Format Selection**

YouTube's signature extraction often fails, making direct MP4+M4A downloads unavailable. Use flexible format selectors:

```bash
# Wrong - often fails with "unavailable"
-f "bestvideo[ext=mp4]+bestaudio[ext=m4a]"

# Correct - falls back to HLS if needed
-f "bv*+ba/b" --merge-output-format mp4
```

**2. yt-dlp Needs FFmpeg**

yt-dlp requires FFmpeg internally for stream merging. Updated Dockerfile:
```dockerfile
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg
```

**3. Demucs Needs soundfile**

Demucs fails to save WAV files without the soundfile backend:
```
RuntimeError: Couldn't find appropriate backend to handle uri
```
Fixed by adding `soundfile` to pip install.

**4. NumPy 2.x Compatibility**

Demucs/PyTorch compiled against NumPy 1.x. Pin version:
```dockerfile
RUN pip install --no-cache-dir "numpy<2" torch==2.1.2+cpu ...
```

**5. JSON Regex Escaping**

Regex patterns in n8n Code nodes require careful JSON escaping:
```javascript
// In JSON file (double backslash becomes single)
"replace(/\\s+/g, ' ')"  // ✓ Becomes \s+ in runtime

// Wrong (quadruple backslash)
"replace(/\\\\s+/g, ' ')"  // ✗ Becomes \\s+ (literal)
```

**6. n8n Permission Model**

n8n runs as `node` user (UID 1000). Files created by containers running as root cannot be deleted by n8n. Solution: Use `docker exec yt-dlp rm -rf` for cleanup (runs as root).

**7. YouTube Authentication**

Bot detection requires cookies:
```bash
# Export from browser
yt-dlp --cookies-from-browser firefox --cookies /tmp/cookies.txt "https://youtube.com"

# Upload to VPS
scp /tmp/cookies.txt root@VPS:/root/videos/cookies.txt

# Use in workflow
docker exec yt-dlp yt-dlp --cookies /data/cookies.txt ...
```

---

#### n8n API vs MCP Tools Decision

**Problem**: MCP tools failed to reliably update workflows with complex JSON (regex patterns, nested expressions).

**Solution**: Use direct n8n API for full workflow updates:

```bash
curl -X PUT "http://localhost:5678/api/v1/workflows/$ID" \
  -H "X-N8N-API-KEY: $N8N_API_KEY" \
  -H "Content-Type: application/json" \
  -d @workflow.json
```

**When to Use Each**:

| Task | Tool |
|------|------|
| List workflows | MCP `n8n_list_workflows` |
| Get workflow details | MCP `n8n_get_workflow` |
| Search nodes/templates | MCP `search_nodes`, `search_templates` |
| Create simple workflow | MCP `n8n_create_workflow` |
| Update with regex/expressions | Direct API PUT |
| Debug update failures | Direct API (better errors) |

---

#### Files Created/Modified

| File | Action | Purpose |
|------|--------|---------|
| `containers/demucs/Dockerfile` | Created | htdemucs_6s with numpy<2, soundfile |
| `containers/yt-dlp/Dockerfile` | Created | yt-dlp + ffmpeg for merging |
| `docker-compose.yml` | Modified | Added demucs, yt-dlp; n8n docker access |
| `n8n-workflows/karaoke-pipeline.json` | Created | 15-node workflow definition |
| `02-Feature-Stage-Split/web-player/*` | Created | Player UI (html, css, js) |
| `02-Feature-Stage-Split/IMPLEMENTATION.md` | Created | Full implementation docs |

**VPS Deployment**:

| Path | Purpose |
|------|---------|
| `/var/www/karaoke/` | Web player + assets |
| `/root/videos/jobs/` | Processing workspace |
| `/root/videos/cookies.txt` | YouTube auth |
| `/etc/nginx/sites-available/karaoke.1215group.com` | NGINX config |

---

#### Verification

```bash
# Test webhook
curl -X POST "https://n8n.1215group.com/webhook/karaoke-submit" \
  -H "Content-Type: application/json" \
  -d '{"url": "https://youtube.com/watch?v=VIDEO_ID"}'

# Check containers
ssh root@VPS 'docker ps --format "table {{.Names}}\t{{.Status}}"'

# View published assets
ssh root@VPS 'ls /var/www/karaoke/videos/'

# Test web player
curl -I https://karaoke.1215group.com
```

**Status**: Fully operational. Successfully processed test video with all 6 stems + video + manifest published.

---

### 2025-12-31 - n8n Workflow Validation Tools

**Goal**: Create Python CLI tools to validate large n8n workflows with Airtable integration.

**Background**: Large n8n workflows (57-101 nodes, 91-173 KB) with 55+ Airtable nodes are difficult to maintain due to:
- Context overflow when analyzing full workflow JSON
- Hardcoded Airtable base/table IDs that break on schema changes
- No automated way to verify field references against live Airtable schema
- Silent failures when Airtable schema drifts

**Solution**: Four Python CLI tools using UV package manager:

| Tool | Purpose |
|------|---------|
| `workflow-indexer` | Extract Airtable node metadata into compact JSON indexes |
| `airtable-validator` | Validate field references against live Airtable schema |
| `hardcoded-detector` | Find hardcoded IDs and generate migration operations |
| `drift-monitor` | Detect Airtable schema changes between validation runs |

**Files Created**:
```
/mnt/x/GitHub/Hostinger/
├── pyproject.toml                    # UV project configuration
├── scripts/
│   ├── __init__.py
│   ├── workflow_indexer.py           # Phase 1: Index extraction
│   ├── airtable_validator.py         # Phase 2: Schema validation
│   ├── hardcoded_detector.py         # Phase 3: ID detection + migration
│   └── drift_monitor.py              # Phase 4: Drift monitoring
│
├── n8n-workflows/
│   ├── .indexes/                     # Compact workflow indexes
│   ├── .validation/                  # Validation reports
│   └── .cache/                       # Schema snapshots
│
└── docs/
    └── n8n-airtable-validation.md    # Comprehensive guide
```

**Key Technical Decisions**:

1. **ID Pattern Detection**: Two Airtable reference patterns exist:
   - `mode: "list"` = hardcoded (vulnerable to schema changes)
   - `mode: "id"` + `={{ expression }}` = expression-based (robust)

2. **Index Compression**: Workflows reduced from 91-173 KB → 5-15 KB indexes containing only Airtable metadata

3. **Migration Operations**: Generates `n8n_update_partial_workflow` operations for converting hardcoded IDs to expression-based references (report-only, no auto-apply)

**Analysis Results**:
| Workflow | Nodes | Airtable | Hardcoded | Expression |
|----------|-------|----------|-----------|------------|
| Content Mate v.1.9.1 | 101 | 19 | 1 | 18 |
| Content Mate v1.9 | 88 | 17 | 1 | 16 |
| AI Clone Automation | 58 | 6 | 6 | 0 |
| Social Scraper | 57 | 13 | 15 | 0 |

**Quick Start**:
```bash
# Install dependencies
uv sync

# Index all workflows
uv run workflow-indexer n8n-workflows/AI-Mate/*.json

# Check for hardcoded IDs
uv run hardcoded-detector n8n-workflows/.indexes/*.index.json --show-ops

# Validate against live Airtable schema
export AIRTABLE_API_KEY=patXXX
uv run airtable-validator n8n-workflows/.indexes/*.index.json
```

**Documentation**: See `docs/n8n-airtable-validation.md` for comprehensive setup and usage guide.

---

### 2025-12-31 - Development Flow Standardization

**Goal**: Establish a robust, documented development workflow with automated backups and clear source-of-truth conventions.

**Background**: The project lacked standardized development practices, backup automation, and clear documentation on what files belong in Git vs VPS. This change implements the "Remote-First" workflow pattern recommended in `docs/flow.md`.

**Changes Made**:

| Category | Change |
|----------|--------|
| **Scripts** | Created `Scripts/backup.sh` - Automated Docker volume backup with cron support |
| **Scripts** | Created `Scripts/dev-start.sh` - Daily development session helper |
| **Documentation** | Added "Source of Truth & Development Flow" section to DEVELOPMENT.md |
| **Documentation** | Updated README.md with Development Flow section and Mermaid diagrams |
| **Documentation** | Created `docs/development-flow-plan.md` - Implementation plan |
| **Documentation** | Updated `docs/flow.md` - Added implementation status |
| **VPS** | Deployed scripts to `/root/Scripts/` |
| **VPS** | Configured cron for daily backups at 3 AM UTC |
| **VPS** | Created `/root/backups/` directory with initial backup |

**New Files**:
```
Scripts/
├── backup.sh      # Volume backup automation (deployed to VPS)
└── dev-start.sh   # Development session helper (deployed to VPS)

docs/
├── development-flow-plan.md  # Implementation plan
└── flow.md                   # Updated with status
```

**Backup Configuration**:
| Setting | Value |
|---------|-------|
| Schedule | Daily at 3:00 AM UTC |
| Volumes | `root_n8n_data`, `root_openwebui_data` |
| Retention | 7 days |
| Location | `/root/backups/` |

**Mermaid Charts Added**:
- Development workflow flowchart (README.md, DEVELOPMENT.md)
- Source of truth diagram (README.md)
- Daily workflow sequence diagram (DEVELOPMENT.md)
- Backup process flowchart (DEVELOPMENT.md)
- Git branching strategy (DEVELOPMENT.md)

**Verification**:
```bash
# On VPS - test dev-start
/root/Scripts/dev-start.sh

# On VPS - test backup
/root/Scripts/backup.sh --no-stop

# Check cron
crontab -l
# Output: 0 3 * * * /root/Scripts/backup.sh >> /var/log/backup.log 2>&1
```

**Security Note**: Secrets (`.env`, `.mcp.json`) were previously removed from git tracking (commit `53a2b3a`). Users should rotate any exposed credentials.

---

### 2025-12-31 - Airtable MCP Installation on VPS

**Goal**: Enable Claude Code on VPS to access Airtable bases directly via MCP.

**Background**: Airtable MCP (`@felores/airtable-mcp-server`) was already configured for local development. This change adds the same capability to VPS-based Claude Code sessions.

**Files Modified**:
| Location | File | Changes |
|----------|------|---------|
| VPS | `/root/.env` | Added `AIRTABLE_API_KEY` |
| VPS | `/root/n8n-workflow-builder/.mcp.json` | Added airtable server configuration |

**VPS .mcp.json Configuration**:
```json
{
  "mcpServers": {
    "n8n-mcp": {
      "command": "docker",
      "args": ["exec", "-i", "n8n-mcp", "node", "dist/mcp/index.js"],
      "env": {
        "MCP_MODE": "stdio",
        "LOG_LEVEL": "error",
        "DISABLE_CONSOLE_OUTPUT": "true"
      }
    },
    "airtable": {
      "command": "npx",
      "args": ["-y", "@felores/airtable-mcp-server"],
      "env": {
        "AIRTABLE_API_KEY": "${AIRTABLE_API_KEY}"
      }
    }
  }
}
```

**Environment Variable Flow**:
```
/root/.env (AIRTABLE_API_KEY=pat...)
    ↓
source /root/.env (loads into shell)
    ↓
Claude Code starts
    ↓
.mcp.json references ${AIRTABLE_API_KEY}
    ↓
npx @felores/airtable-mcp-server receives token
```

**Security**:
- Token stored in `/root/.env` only (not in git)
- File permissions set to `600` (root read/write only)
- Token scopes: `schema.bases:read`, `data.records:read`, `data.records:write`

**Verification**:
```bash
ssh root@VPS_HOST
cd /root/n8n-workflow-builder
source /root/.env
claude
# Then: /mcp (should show both n8n-mcp and airtable)
```

**Available Airtable MCP Tools**:
| Tool | Description |
|------|-------------|
| `list_bases` | List all accessible Airtable bases |
| `list_tables` | List tables in a base |
| `list_records` | List records from a table |
| `create_record` | Create a new record |
| `update_record` | Update an existing record |
| `delete_record` | Delete a record |
| `search_records` | Search for records |

---

### 2025-12-31 - Custom STDIO Healthcheck for n8n-mcp

**Goal**: Fix false "unhealthy" status for n8n-mcp container running in STDIO mode.

**Problem**: The n8n-mcp Docker image includes a healthcheck designed for HTTP mode (port 3000). In STDIO mode, no HTTP server runs, causing perpetual "unhealthy" status.

**Solution**: Custom healthcheck that sends JSON-RPC initialize request via STDIO and verifies response.

**Files Modified**:
| File | Changes |
|------|---------|
| `docker-compose.yml` | Added custom healthcheck to n8n-mcp service |

**Healthcheck Configuration**:
```yaml
healthcheck:
  test: ["CMD-SHELL", "echo '{\"jsonrpc\":\"2.0\",...}' | timeout 5 node dist/mcp/index.js | grep -q 'protocolVersion'"]
  interval: 60s
  timeout: 10s
  start_period: 10s
  retries: 3
```

**Result**: n8n-mcp now correctly reports "healthy" when MCP server is functional.

---

### 2025-12-31 - n8n v2.0 Full v1.x Compatibility Mode

**Goal**: Configure n8n to behave like v1.x by removing all v2.0 security restrictions.

**Background**: n8n v2.0 introduced "secure by default" changes that block certain nodes and restrict file/env access. For single-user self-hosted environments, these restrictions can be disabled.

**Files Modified**:
| File | Changes |
|------|---------|
| `docker-compose.yml` | Added 5 environment variables to n8n service |

**Environment Variables Added**:
```yaml
# v1.x full compatibility - removes ALL v2.0 security restrictions
- NODES_EXCLUDE="[]"
- N8N_BLOCK_ENV_ACCESS_IN_NODE=false
- N8N_RESTRICT_FILE_ACCESS_TO=/
- N8N_GIT_NODE_DISABLE_BARE_REPOS=false
- N8N_BLOCK_FILE_ACCESS_TO_N8N_FILES=false
```

**What This Enables**:
| Feature | v2.0 Default | Now |
|---------|--------------|-----|
| Execute Command node | Blocked | Enabled |
| Local File Trigger node | Blocked | Enabled |
| `$env.*` in expressions/Code | Blocked | Enabled |
| File read/write paths | `~/.n8n-files` only | Any path (`/`) |
| Git bare repositories | Blocked | Enabled |
| Access to `.n8n` paths | Blocked | Enabled |

**Security Warning**: This configuration removes all v2.0 security hardening. Only appropriate for trusted single-user environments. Any workflow author can:
- Execute arbitrary shell commands
- Read all environment variables (including secrets)
- Access any file on the filesystem

**Rollback**: Remove the 5 environment variables from `docker-compose.yml` and restart n8n.

**Documentation**: See `docs/12.n8n-V2.0-breakages.md` for comprehensive v2.0 breaking changes reference.

---

### 2025-12-31 - Local Development Setup Improvements

**Changes**:
- Renamed `.env.example` → `env.example` (avoids dotfile visibility issues on some systems)
- Documented Node.js requirement for local n8n-mcp development

**Node.js Requirement**:

For local Claude Code with n8n-mcp via SSH, Node.js is **not required** on the local machine - the MCP server runs inside the Docker container on the VPS.

However, if you want to run n8n-mcp locally (without SSH), you need:
- Node.js 20.x or later
- npm or pnpm

```bash
# Check Node.js version
node --version  # Should be v20.x or higher

# Install via nvm (recommended)
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
source ~/.bashrc
nvm install 20
nvm use 20
```

**Files Changed**:
| File | Change |
|------|--------|
| `.env.example` → `env.example` | Renamed for visibility |
| `README.md` | Updated references to `env.example` |
| `DEVELOPMENT.md` | Added Node.js requirements |

---

### 2025-12-30 - n8n/OpenWebUI Integration (Env-First v0.3.0)

**Goal**: Eliminate manual webhook URL copy/paste by using environment variables

**Files Modified**:
| File | Changes |
|------|---------|
| `Scripts/n8n_pipe.py` | Upgraded v0.2.0 → v0.3.0 (env-first, fixed return bug) |
| `docker-compose.yml` | Added N8N_WEBHOOK_* vars to openwebui + n8n services |
| `.env` | Added N8N_WEBHOOK_BEARER_TOKEN + N8N_PUBLIC_WEBHOOK_URL |
| `.env.example` | Added template for all webhook integration vars |

**n8n Workflow Updated**:
- Workflow ID: `USe8ZT86Qc1vd7rL` ("OpenWebUI Ollama Chat")
- Added Auth Guard Code node after Webhook trigger
- New flow: `Webhook → Auth Guard → Call Ollama → Format Output → Respond`

**Key Design Decisions**:
1. **Env-first precedence**: env vars win over Valves (never touch UI)
2. **Internal Docker URL**: `http://n8n:5678` (no external network hop)
3. **Base+Path pattern**: Path stays constant, base can change per env
4. **Token in env**: Shared between n8n and OpenWebUI
5. **Auth Guard no-op**: Empty token skips auth (useful for debugging)

**Environment Variables Added**:
```env
# In openwebui service
N8N_WEBHOOK_BASE_URL: ${N8N_WEBHOOK_BASE_URL:-http://n8n:5678}
N8N_WEBHOOK_PATH: ${N8N_WEBHOOK_PATH:-openwebui-chat}
N8N_WEBHOOK_URL: ${N8N_WEBHOOK_URL:-}  # Optional full override
N8N_WEBHOOK_BEARER_TOKEN: ${N8N_WEBHOOK_BEARER_TOKEN:-}
N8N_WEBHOOK_TIMEOUT_SECONDS: ${N8N_WEBHOOK_TIMEOUT_SECONDS:-120}

# In n8n service
WEBHOOK_URL: ${N8N_PUBLIC_WEBHOOK_URL:-https://n8n.1215group.com}
N8N_WEBHOOK_BEARER_TOKEN: ${N8N_WEBHOOK_BEARER_TOKEN:-}
```

**Pipe URL Resolution Order** (env-first):
1. `N8N_WEBHOOK_URL` (env full override)
2. `N8N_WEBHOOK_BASE_URL` + `N8N_WEBHOOK_PATH` (env)
3. Valve full URL
4. Valve base+path (with env defaults)

**Testing**:
```bash
# From VPS host
source .env
curl -X POST http://localhost:5678/webhook/openwebui-chat \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $N8N_WEBHOOK_BEARER_TOKEN" \
  -d '{"sessionId":"test","chatInput":"What is 2+2?"}' \
  --max-time 120

# From OpenWebUI container
docker exec -it open-webui curl -X POST http://n8n:5678/webhook/openwebui-chat \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $N8N_WEBHOOK_BEARER_TOKEN" \
  -d '{"sessionId":"test","chatInput":"Hello"}' \
  --max-time 120
```

**Documentation**: See `docs/n8n-pipelines/n8n-pipe-plan-update.md` for full implementation guide

---

### 2025-12-30 - MCP Connection Troubleshooting

**Issue**: Local Claude Code failing to connect to n8n-mcp on VPS

**Root Cause Analysis**:
1. Stale SSH ControlMaster socket at `~/.ssh/control:148.230.95.154:22:root` was refusing new sessions
2. n8n-mcp container showing "unhealthy" status (false positive - healthcheck designed for HTTP mode, not STDIO)

**Diagnosis Steps**:
1. Verified `.mcp.json` configuration (correct)
2. Tested SSH connectivity with BatchMode (working, but socket warnings)
3. Checked container status (running but unhealthy)
4. Validated container internals - Node and file paths (correct)
5. Manually tested MCP server via SSH (working - returned 21 tools)
6. Identified stale SSH socket as culprit

**Fix Applied**:
```bash
rm -f ~/.ssh/control:$VPS_HOST:22:root
```

**Verified**:
- MCP JSON-RPC request returns all 21 tools
- `n8n_list_workflows` successfully retrieves 2 workflows from VPS

**Documentation**: Added troubleshooting sections for SSH ControlMaster and container health status

---

### 2025-12-30 - Local Development Setup

**Added**:
- `.mcp.json` with SSH + docker exec configuration
- `skills/` directory with 7 n8n skills (36 files)
- `.claude/agents/` with 7 specialized agents
- `docs/N8N_MCP_LOCAL_SETUP.md` documentation
- Symlinks from `~/.claude/skills/` to repo skills

**Updated**:
- `.claude/settings.local.json` with MCP permissions
- `CLAUDE.md` with local development section
- `README.md` with updated architecture
- `DEVELOPMENT.md` with comprehensive documentation

**Verified**:
- SSH connectivity to VPS
- n8n-mcp container responding
- All 17 MCP tools available
- `n8n_list_workflows` returns data

### 2025-12-30 - Initial Platform Deployment

**Phase 1: Core Services**
- Deployed n8n workflow automation (port 5678)
- Deployed FFmpeg utility container
- Created shared `/root/videos` storage

**Phase 2: Claude Code Integration**
- Installed Node.js 20.x and Claude Code CLI
- Deployed n8n-mcp container for MCP integration
- Installed 7 n8n-skills for workflow expertise

**Phase 3: SSL Configuration**
- Installed NGINX reverse proxy
- Obtained Let's Encrypt certificates
- Configured HTTPS with auto-redirect
- Enabled secure cookies

**Phase 4: Ollama Integration**
- Added Ollama as dedicated Docker service
- Created persistent `ollama_data` volume
- Configured OpenWebUI and n8n connections
- Fixed health check (ollama list vs curl)
- Pulled and tested llama3.2:3b model

**Phase 5: Repository Preparation**
- Created `.env` and `.env.example`
- Added comprehensive `.gitignore`
- Sanitized documentation
- Generated `webui_secret.key`

---

**Last Updated**: 2026-01-01 (Local MP4 File Ingestion)
