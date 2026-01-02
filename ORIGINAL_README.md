# Hostinger VPS - AI Automation Platform

Self-hosted AI inference and workflow automation platform running on Hostinger KVM-8 VPS (8 vCPU, 32GB RAM, no GPU).

## Features

- **Local LLM Inference** - Ollama running open-source models (Llama, Mistral, etc.)
- **Web Chat Interface** - OpenWebUI provides ChatGPT-like experience
- **Workflow Automation** - n8n for AI-powered automation workflows
- **Claude Code Integration** - Local or remote AI-assisted workflow development via n8n-MCP
- **Media Processing** - FFmpeg container for video/audio workflows
- **HTTPS Everywhere** - Let's Encrypt SSL with auto-renewal

## Quick Start

### Option 1: Local Development (Recommended)

Work locally with Claude Code connected to remote n8n:

```bash
# Clone repository
git clone <repository-url>
cd Hostinger

# Configure environment
cp .env.example .env
# Edit .env with your VPS credentials

# Start Claude Code
claude

# Verify n8n-mcp connection
/mcp
```

### Option 2: Remote Development on VPS

SSH to VPS and work directly:

```bash
ssh root@YOUR_VPS_IP
cd /root/n8n-workflow-builder
claude
```

**Important:** You must launch Claude Code from `/root/n8n-workflow-builder/` to access both:

| Component | Location | Why This Directory |
|-----------|----------|-------------------|
| **Skills (7)** | `/root/.claude/skills/` | Global - loaded from any directory |
| **Agents (7)** | `/root/n8n-workflow-builder/.claude/agents/` | Project-local - requires this directory |
| **`.mcp.json`** | `/root/n8n-workflow-builder/.mcp.json` | Project-local - requires this directory |

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        Local Development                            │
│  ┌──────────────┐                                                   │
│  │ Claude Code  │──SSH──┐                                           │
│  │   (Local)    │       │                                           │
│  └──────────────┘       │                                           │
│         ↓               │                                           │
│  ┌──────────────┐       │                                           │
│  │   skills/    │       │                                           │
│  │   agents/    │       │                                           │
│  └──────────────┘       │                                           │
└─────────────────────────┼───────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     VPS (Hostinger KVM-8)                           │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                    NGINX (SSL/TLS)                           │   │
│  └──────────────────────────┬──────────────────────────────────┘   │
│              ┌──────────────┴──────────────┐                        │
│              ▼                             ▼                        │
│  ┌──────────────────┐          ┌──────────────────┐                │
│  │    OpenWebUI     │          │       n8n        │                │
│  │   (port 3000)    │          │   (port 5678)    │                │
│  └────────┬─────────┘          └────────┬─────────┘                │
│           │                             │                           │
│           └──────────┬──────────────────┘                          │
│                      ▼                                              │
│           ┌──────────────────┐     ┌──────────────────┐            │
│           │     Ollama       │     │     n8n-mcp      │◄─── SSH    │
│           │   (internal)     │     │     (stdio)      │            │
│           └────────┬─────────┘     └──────────────────┘            │
│                    ▼                                                │
│           ┌──────────────────┐                                      │
│           │   ollama_data    │                                      │
│           │    (models)      │                                      │
│           └──────────────────┘                                      │
└─────────────────────────────────────────────────────────────────────┘
```

## Services

| Service | URL | Description |
|---------|-----|-------------|
| OpenWebUI | https://openwebui.1215group.com | AI chat interface |
| n8n | https://n8n.1215group.com | Workflow automation |

## Repository Structure (Local)

```
Hostinger/                    # Local repository
├── apps/                     # Frontend applications
│   └── karaoke-ui/           # React Karaoke Player
├── containers/               # Custom Docker images
│   ├── demucs/
│   └── yt-dlp/
├── n8n-workflows/            # Workflow JSON definitions
├── .mcp.json                 # MCP server config (SSH to VPS)
├── docker-compose.yml        # Service orchestration (synced to VPS)
├── .env                      # Environment variables (not in git)
├── .env.example              # Environment template
│
├── skills/                   # n8n expert skills (7 skills)
│   ├── n8n-code-javascript/
│   ├── n8n-code-python/
│   ├── n8n-expression-syntax/
│   ├── n8n-mcp-tools-expert/
│   ├── n8n-node-configuration/
│   ├── n8n-validation-expert/
│   └── n8n-workflow-patterns/
│
├── .claude/
│   ├── agents/               # Specialized n8n agents (7 agents)
│   └── settings.local.json   # Claude Code permissions
│
├── docs/
│   ├── N8N_MCP_LOCAL_SETUP.md
│   ├── ai_compute_automation_platform_prd.md
│   └── ...
│
├── CLAUDE.md                 # Claude Code instructions
├── DEVELOPMENT.md            # Comprehensive build guide
└── README.md                 # This file
```

## VPS Directory Structure

```
/root/                        # VPS main directory
├── docker-compose.yml        # Service orchestration (MAIN CONFIG)
├── .env                      # Environment variables
├── webui_secret.key          # Docker secret for OpenWebUI
│
├── videos/                   # Shared media storage
│   └── ...                   # Video files for FFmpeg/n8n
│
├── n8n-workflow-builder/     # Claude Code working directory (VPS mode)
│   ├── .mcp.json             # MCP config for VPS Claude Code
│   └── .claude/              # Claude settings
│
└── DEVELOPMENT.md            # Synced development log

# Docker Volumes (managed by Docker)
ollama_data                   # Model storage (~5-20GB per model)
openwebui_data                # Chat history, users
n8n_data                      # Workflows, credentials (CRITICAL)
```

### Key VPS Paths

| Path | Purpose |
|------|---------|
| `/root/docker-compose.yml` | Main service configuration |
| `/root/.env` | Environment variables (N8N_API_KEY, etc.) |
| `/root/videos/` | Shared video storage (n8n, FFmpeg) |
| `/root/n8n-workflow-builder/` | Claude Code VPS workspace |

## Available n8n-MCP Tools

| Category | Tools |
|----------|-------|
| **Node Discovery** | `search_nodes`, `get_node`, `get_node_essentials` |
| **Validation** | `validate_node`, `validate_workflow` |
| **Templates** | `search_templates`, `get_template` |
| **Workflow CRUD** | `n8n_create_workflow`, `n8n_get_workflow`, `n8n_update_*`, `n8n_delete_workflow`, `n8n_list_workflows` |
| **Testing** | `n8n_test_workflow`, `n8n_validate_workflow`, `n8n_autofix_workflow` |
| **Executions** | `n8n_executions` |

## Configuration

### Environment Variables

| Variable | Description |
|----------|-------------|
| `N8N_API_KEY` | API key for n8n (generate in n8n Settings → API) |
| `VPS_HOST` | VPS IP address |
| `VPS_USER` | SSH username (default: `root`) |

### Docker Services

| Service | Image | Purpose |
|---------|-------|---------|
| `ollama` | `ollama/ollama:latest` | LLM inference engine |
| `openwebui` | `ghcr.io/open-webui/open-webui:latest` | Chat interface |
| `n8n` | `docker.n8n.io/n8nio/n8n` | Workflow automation |
| `n8n-mcp` | `ghcr.io/czlonkowski/n8n-mcp:latest` | Claude Code integration |
| `ffmpeg` | `linuxserver/ffmpeg:latest` | Media processing |

## Commands

```bash
# VPS - Service Management
docker compose ps              # Check status
docker compose logs -f n8n     # View logs
docker compose restart n8n     # Restart service

# VPS - Model Management
docker exec ollama ollama list           # List models
docker exec ollama ollama pull mistral   # Pull model
docker exec ollama ollama rm llama3.2    # Remove model

# Local - Claude Code
claude                         # Start Claude Code
/mcp                          # Check MCP connections
```

## Updating Services

### Update All Services (VPS)

```bash
# SSH to VPS
source .env && ssh $VPS_USER@$VPS_HOST

# Pull latest images and restart
docker compose pull
docker compose up -d

# Verify all services are healthy
docker compose ps
```

### Update n8n-mcp Only

```bash
# From local machine (uses SSH)
source .env && ssh $VPS_USER@$VPS_HOST 'docker compose pull n8n-mcp && docker compose up -d n8n-mcp'

# Verify version
source .env && ssh $VPS_USER@$VPS_HOST 'docker exec n8n-mcp cat package.json | grep version'
```

### Update Ollama Models

```bash
# SSH to VPS first, then:
docker exec ollama ollama pull llama3.2:3b   # Pull/update model
docker exec ollama ollama list               # Verify models
```

### Version Information

| Service | Check Version Command |
|---------|----------------------|
| n8n-mcp | `docker exec n8n-mcp cat package.json \| grep version` |
| n8n | `docker exec n8n n8n --version` |
| Ollama | `docker exec ollama ollama --version` |
| All images | `docker compose images` |

### n8n-mcp Release Notes

Check for updates and new features:
- [GitHub Releases](https://github.com/czlonkowski/n8n-mcp/releases)
- [Docker Images](https://github.com/czlonkowski/n8n-mcp/pkgs/container/n8n-mcp)

## Documentation

| Document | Purpose |
|----------|---------|
| [README.md](README.md) | Project overview (this file) |
| [DEVELOPMENT.md](DEVELOPMENT.md) | Comprehensive build guide |
| [CLAUDE.md](CLAUDE.md) | Claude Code instructions |
| [docs/N8N_MCP_LOCAL_SETUP.md](docs/N8N_MCP_LOCAL_SETUP.md) | Local n8n-MCP setup |

## Security

- **HTTPS Only** - All traffic encrypted via Let's Encrypt
- **Internal Services** - Ollama not exposed externally
- **Secure Cookies** - n8n uses secure session cookies
- **SSH Authentication** - Key-based auth for VPS access
- **Docker Secrets** - Sensitive data managed securely

## License

MIT License - See [LICENSE](LICENSE) for details.

---

**Built:** 2026-01-01 | **VPS:** Hostinger KVM-8 (8 vCPU, 32GB RAM, Ubuntu 24.04)
