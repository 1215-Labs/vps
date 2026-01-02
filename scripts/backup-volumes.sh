#!/bin/bash
# Backup all Docker volumes to tar.gz archives

set -e

BACKUP_DIR="${1:-./volume-backups}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

mkdir -p "$BACKUP_DIR"

echo "Starting volume backup to $BACKUP_DIR..."

# Backup n8n data
echo "Backing up n8n workflows and data..."
docker run --rm \
  -v hostinger_n8n_data:/data \
  -v "$BACKUP_DIR":/backup \
  alpine tar czf "/backup/n8n-data-$TIMESTAMP.tar.gz" -C /data .

# Backup OpenWebUI data
echo "Backing up OpenWebUI data..."
docker run --rm \
  -v hostinger_openwebui_data:/data \
  -v "$BACKUP_DIR":/backup \
  alpine tar czf "/backup/openwebui-data-$TIMESTAMP.tar.gz" -C /data .

# Backup Ollama models
echo "Backing up Ollama models..."
docker run --rm \
  -v hostinger_ollama_data:/data \
  -v "$BACKUP_DIR":/backup \
  alpine tar czf "/backup/ollama-data-$TIMESTAMP.tar.gz" -C /data .

# Backup videos directory
if [ -d /root/videos ]; then
  echo "Backing up videos directory..."
  tar czf "$BACKUP_DIR/videos-$TIMESTAMP.tar.gz" -C /root videos/
fi

# Backup karaoke web files
if [ -d /var/www/karaoke ]; then
  echo "Backing up karaoke web files..."
  tar czf "$BACKUP_DIR/karaoke-www-$TIMESTAMP.tar.gz" -C /var/www karaoke/
fi

echo "Backup complete!"
echo "Backup files:"
ls -lh "$BACKUP_DIR"/*-$TIMESTAMP.tar.gz
