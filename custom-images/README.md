# Custom Docker Images

This directory contains saved Docker images for custom-built services.

## Images Included

### 1. yt-dlp (215 MB)
**Purpose**: YouTube video/audio downloader for karaoke content acquisition

**Original Dockerfile** (needs reconstruction):
```dockerfile
FROM python:3.11-slim

RUN pip install --no-cache-dir yt-dlp

WORKDIR /downloads

CMD ["tail", "-f", "/dev/null"]
```

**Usage in workflows**:
- Download karaoke backing tracks
- Extract audio from YouTube videos
- Batch download playlists

**Restore image**:
```bash
docker load < yt-dlp.tar.gz
```

### 2. demucs (566 MB)
**Purpose**: AI-powered audio source separation for vocal/instrumental splitting

**Original Dockerfile** (needs reconstruction):
```dockerfile
FROM python:3.11-slim

# Install system dependencies
RUN apt-get update && apt-get install -y \
    ffmpeg \
    && rm -rf /var/lib/apt/lists/*

# Install demucs
RUN pip install --no-cache-dir demucs

WORKDIR /audio

CMD ["tail", "-f", "/dev/null"]
```

**Usage in workflows**:
- Separate vocals from instrumentals
- Create karaoke tracks from full songs
- Audio enhancement and cleanup

**Restore image**:
```bash
docker load < demucs.tar.gz
```

## Rebuilding Images

If you need to rebuild these images from scratch:

### yt-dlp
```bash
docker build -t hostinger-yt-dlp:latest - <<'EOF'
FROM python:3.11-slim
RUN pip install --no-cache-dir yt-dlp
WORKDIR /downloads
CMD ["tail", "-f", "/dev/null"]
EOF
```

### demucs
```bash
docker build -t hostinger-demucs:latest - <<'EOF'
FROM python:3.11-slim
RUN apt-get update && apt-get install -y ffmpeg && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir demucs
WORKDIR /audio
CMD ["tail", "-f", "/dev/null"]
EOF
```

## Integration with n8n

These containers are used via Docker execution nodes in n8n workflows:

**Example yt-dlp execution**:
```bash
docker exec yt-dlp yt-dlp \
  --extract-audio \
  --audio-format mp3 \
  --audio-quality 0 \
  -o "/downloads/%(title)s.%(ext)s" \
  "https://youtube.com/watch?v=VIDEO_ID"
```

**Example demucs execution**:
```bash
docker exec demucs python -m demucs \
  --two-stems=vocals \
  -o /audio/output \
  /audio/input/song.mp3
```

## Storage Considerations

These images are stored as `.tar.gz` files totaling **781 MB**. For version control:

1. **Option 1**: Use Git LFS
   ```bash
   git lfs track "*.tar.gz"
   git add .gitattributes
   ```

2. **Option 2**: Store externally (S3, Docker Hub, etc.)
   ```bash
   # Push to Docker Hub
   docker tag hostinger-yt-dlp:latest username/yt-dlp:latest
   docker push username/yt-dlp:latest
   ```

3. **Option 3**: Rebuild from Dockerfile (recommended)
   - Maintain Dockerfiles in version control
   - Rebuild during deployment
   - Smaller repository size

## Maintenance

### Update yt-dlp
```bash
docker exec yt-dlp pip install --upgrade yt-dlp
docker commit yt-dlp hostinger-yt-dlp:latest
```

### Update demucs
```bash
docker exec demucs pip install --upgrade demucs
docker commit demucs hostinger-demucs:latest
```

## Notes

- Both images use `tail -f /dev/null` to keep containers running
- Containers are invoked via `docker exec` from n8n workflows
- Volume mounts provide access to `/root/videos` for shared storage
- No exposed ports needed (exec-only containers)
