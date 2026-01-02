#!/bin/bash
# Restore Docker volumes from tar.gz archives

set -e

if [ $# -lt 1 ]; then
  echo "Usage: $0 <backup-directory>"
  echo "Example: $0 ./volume-backups"
  exit 1
fi

BACKUP_DIR="$1"

if [ ! -d "$BACKUP_DIR" ]; then
  echo "Error: Backup directory not found: $BACKUP_DIR"
  exit 1
fi

echo "Restoring volumes from $BACKUP_DIR..."

# Find latest backups
N8N_BACKUP=$(ls -t "$BACKUP_DIR"/n8n-data-*.tar.gz 2>/dev/null | head -1)
OPENWEBUI_BACKUP=$(ls -t "$BACKUP_DIR"/openwebui-data-*.tar.gz 2>/dev/null | head -1)
OLLAMA_BACKUP=$(ls -t "$BACKUP_DIR"/ollama-data-*.tar.gz 2>/dev/null | head -1)

# Restore n8n data
if [ -n "$N8N_BACKUP" ]; then
  echo "Restoring n8n data from $N8N_BACKUP..."
  docker run --rm \
    -v hostinger_n8n_data:/data \
    -v "$BACKUP_DIR":/backup \
    alpine sh -c "rm -rf /data/* && tar xzf /backup/$(basename $N8N_BACKUP) -C /data"
else
  echo "Warning: No n8n backup found"
fi

# Restore OpenWebUI data
if [ -n "$OPENWEBUI_BACKUP" ]; then
  echo "Restoring OpenWebUI data from $OPENWEBUI_BACKUP..."
  docker run --rm \
    -v hostinger_openwebui_data:/data \
    -v "$BACKUP_DIR":/backup \
    alpine sh -c "rm -rf /data/* && tar xzf /backup/$(basename $OPENWEBUI_BACKUP) -C /data"
else
  echo "Warning: No OpenWebUI backup found"
fi

# Restore Ollama models
if [ -n "$OLLAMA_BACKUP" ]; then
  echo "Restoring Ollama models from $OLLAMA_BACKUP..."
  docker run --rm \
    -v hostinger_ollama_data:/data \
    -v "$BACKUP_DIR":/backup \
    alpine sh -c "rm -rf /data/* && tar xzf /backup/$(basename $OLLAMA_BACKUP) -C /data"
else
  echo "Warning: No Ollama backup found"
fi

echo "Restore complete!"
echo "Restart containers to apply changes:"
echo "  docker compose restart"
