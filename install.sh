#!/bin/bash
# Digital Office Installer
# Usage: curl -fsSL https://raw.githubusercontent.com/aegis-agent/digital-office/main/install.sh | bash
#
# Prerequisites:
# - Fresh Ubuntu 24.04 LTS server (Hetzner AX41 or similar)
# - Root or sudo access
# - At least 64GB RAM (for Qwen 3 30B)
#
# What this installs:
# - Docker + Docker Compose
# - n8n (workflow orchestration)
# - PostgreSQL 16 + pgvector (Mensa knowledge base)
# - Ollama + Qwen 3 models (local AI)
# - Whisper ASR (transcription)
# - Traefik (reverse proxy + SSL)
# - Digital Office agent runtime
# - Claude Code (development interface)

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1"; exit 1; }
info() { echo -e "${BLUE}[i]${NC} $1"; }

# Banner
cat << 'EOF'
╔══════════════════════════════════════════════════════════════╗
║                                                              ║
║     ██████╗ ██╗ ██████╗ ██╗████████╗ █████╗ ██╗             ║
║     ██╔══██╗██║██╔════╝ ██║╚══██╔══╝██╔══██╗██║             ║
║     ██║  ██║██║██║  ███╗██║   ██║   ███████║██║             ║
║     ██║  ██║██║██║   ██║██║   ██║   ██╔══██║██║             ║
║     ██████╔╝██║╚██████╔╝██║   ██║   ██║  ██║███████╗        ║
║     ╚═════╝ ╚═╝ ╚═════╝ ╚═╝   ╚═╝   ╚═╝  ╚═╝╚══════╝        ║
║                                                              ║
║      ██████╗ ███████╗███████╗██╗ ██████╗███████╗            ║
║     ██╔═══██╗██╔════╝██╔════╝██║██╔════╝██╔════╝            ║
║     ██║   ██║█████╗  █████╗  ██║██║     █████╗              ║
║     ██║   ██║██╔══╝  ██╔══╝  ██║██║     ██╔══╝              ║
║     ╚██████╔╝██║     ██║     ██║╚██████╗███████╗            ║
║      ╚═════╝ ╚═╝     ╚═╝     ╚═╝ ╚═════╝╚══════╝            ║
║                                                              ║
║     5 AI Employees • WhatsApp-First • Self-Hosted           ║
║                                                              ║
╚══════════════════════════════════════════════════════════════╝
EOF

echo ""
info "Digital Office Installer v1.0"
info "This will set up your private AI team on this server."
echo ""

# Check requirements
check_requirements() {
    log "Checking requirements..."

    # Check if running as root or with sudo
    if [[ $EUID -ne 0 ]] && ! sudo -v &>/dev/null; then
        error "This script requires root or sudo access"
    fi

    # Check Ubuntu version
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        if [[ "$ID" != "ubuntu" ]] || [[ "${VERSION_ID%%.*}" -lt 22 ]]; then
            warn "Recommended: Ubuntu 22.04 or 24.04 LTS"
        fi
    fi

    # Check RAM
    TOTAL_RAM=$(free -g | awk '/^Mem:/{print $2}')
    if [[ $TOTAL_RAM -lt 32 ]]; then
        warn "Detected ${TOTAL_RAM}GB RAM. Recommended: 64GB for Qwen 3 30B"
        warn "Local models will be limited. Consider using smaller models."
    fi

    # Check disk space
    FREE_DISK=$(df -BG / | awk 'NR==2 {print $4}' | tr -d 'G')
    if [[ $FREE_DISK -lt 100 ]]; then
        warn "Detected ${FREE_DISK}GB free disk. Recommended: 200GB+"
    fi

    log "Requirements check complete"
}

# Install base dependencies
install_base() {
    log "Installing base dependencies..."

    sudo apt-get update -qq
    sudo apt-get install -y -qq \
        curl wget git jq unzip \
        build-essential python3 python3-pip python3-venv \
        ca-certificates gnupg lsb-release \
        ufw fail2ban

    log "Base dependencies installed"
}

# Install Docker
install_docker() {
    if command -v docker &> /dev/null; then
        log "Docker already installed: $(docker --version)"
        return
    fi

    log "Installing Docker..."

    # Add Docker's official GPG key
    sudo install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    sudo chmod a+r /etc/apt/keyrings/docker.gpg

    # Add the repository
    echo \
        "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
        $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
        sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

    sudo apt-get update -qq
    sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    # Add current user to docker group
    sudo usermod -aG docker $USER

    log "Docker installed"
}

# Install Claude Code
install_claude_code() {
    if command -v claude &> /dev/null; then
        log "Claude Code already installed: $(claude --version 2>/dev/null || echo 'installed')"
        return
    fi

    log "Installing Claude Code..."

    # Install via npm (requires Node.js)
    if ! command -v node &> /dev/null; then
        curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
        sudo apt-get install -y -qq nodejs
    fi

    sudo npm install -g @anthropic-ai/claude-code

    log "Claude Code installed"
}

# Create directory structure
create_directories() {
    log "Creating directory structure..."

    INSTALL_DIR="${INSTALL_DIR:-/opt/digital-office}"
    DATA_DIR="${DATA_DIR:-/var/lib/digital-office}"

    sudo mkdir -p "$INSTALL_DIR"/{agents,config,scripts,mensa}
    sudo mkdir -p "$DATA_DIR"/{postgres,minio,n8n,ollama,whisper,logs}
    sudo mkdir -p "$HOME/.digital-office"

    # Set ownership
    sudo chown -R $USER:$USER "$INSTALL_DIR"
    sudo chown -R $USER:$USER "$DATA_DIR"

    log "Directories created at $INSTALL_DIR"
}

# Generate configuration
generate_config() {
    log "Generating configuration..."

    # Generate secrets if not exists
    CONFIG_FILE="$HOME/.digital-office/config.env"

    if [[ -f "$CONFIG_FILE" ]]; then
        warn "Config file exists, preserving: $CONFIG_FILE"
        return
    fi

    # Generate random passwords
    POSTGRES_PASSWORD=$(openssl rand -base64 24 | tr -dc 'a-zA-Z0-9' | head -c 32)
    N8N_ENCRYPTION_KEY=$(openssl rand -base64 32)
    MINIO_SECRET_KEY=$(openssl rand -base64 24 | tr -dc 'a-zA-Z0-9' | head -c 32)

    cat > "$CONFIG_FILE" << EOF
# Digital Office Configuration
# Generated: $(date -Iseconds)

# =============================================================================
# REQUIRED: Fill these in before starting
# =============================================================================

# Your domain (e.g., office.yourbusiness.com)
DOMAIN=

# Twilio (WhatsApp Business + Voice)
TWILIO_ACCOUNT_SID=
TWILIO_AUTH_TOKEN=
TWILIO_WHATSAPP_NUMBER=

# Vapi.ai (Voice)
VAPI_API_KEY=
VAPI_PHONE_NUMBER=

# Z.ai (GLM-4.7 access)
ZAI_API_KEY=

# Claude (Premium tier - get from claude.ai subscription)
CLAUDE_OAUTH_TOKEN=

# Clawd.bot (Personal WhatsApp for Anna)
CLAWDBOT_API_KEY=

# Google Workspace (for Rachel - calendar, email)
GOOGLE_CLIENT_ID=
GOOGLE_CLIENT_SECRET=
GOOGLE_REFRESH_TOKEN=

# Dad's phone number for approvals (with country code, e.g., +447123456789)
APPROVAL_PHONE_NUMBER=

# =============================================================================
# AUTO-GENERATED: Don't change unless you know what you're doing
# =============================================================================

# PostgreSQL (Mensa)
POSTGRES_USER=mensa
POSTGRES_PASSWORD=$POSTGRES_PASSWORD
POSTGRES_DB=digital_office

# n8n
N8N_ENCRYPTION_KEY=$N8N_ENCRYPTION_KEY
N8N_USER_MANAGEMENT_DISABLED=true

# MinIO (Object Storage)
MINIO_ROOT_USER=mensa
MINIO_ROOT_PASSWORD=$MINIO_SECRET_KEY

# Paths
INSTALL_DIR=$INSTALL_DIR
DATA_DIR=$DATA_DIR

# Model routing thresholds
LOCAL_MODEL=qwen3:30b
LOCAL_VISION_MODEL=qwen2.5-vl:latest
WORKHORSE_MODEL=glm-4.7
PREMIUM_MODEL=claude-sonnet-4-20250514
EOF

    chmod 600 "$CONFIG_FILE"

    log "Configuration template created: $CONFIG_FILE"
    warn "IMPORTANT: Edit $CONFIG_FILE and fill in the REQUIRED fields"
}

# Create Docker Compose file
create_docker_compose() {
    log "Creating Docker Compose configuration..."

    cat > "$INSTALL_DIR/docker-compose.yml" << 'COMPOSE'
version: '3.8'

services:
  # =============================================================================
  # REVERSE PROXY
  # =============================================================================
  traefik:
    image: traefik:v3.0
    container_name: do-traefik
    restart: unless-stopped
    command:
      - "--api.dashboard=true"
      - "--providers.docker=true"
      - "--providers.docker.exposedbydefault=false"
      - "--entrypoints.web.address=:80"
      - "--entrypoints.websecure.address=:443"
      - "--certificatesresolvers.letsencrypt.acme.httpchallenge=true"
      - "--certificatesresolvers.letsencrypt.acme.httpchallenge.entrypoint=web"
      - "--certificatesresolvers.letsencrypt.acme.email=${ACME_EMAIL:-admin@example.com}"
      - "--certificatesresolvers.letsencrypt.acme.storage=/letsencrypt/acme.json"
      - "--entrypoints.web.http.redirections.entryPoint.to=websecure"
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - ${DATA_DIR}/traefik:/letsencrypt
    networks:
      - digital-office

  # =============================================================================
  # ORCHESTRATION
  # =============================================================================
  n8n:
    image: n8nio/n8n:latest
    container_name: do-n8n
    restart: unless-stopped
    environment:
      - N8N_ENCRYPTION_KEY=${N8N_ENCRYPTION_KEY}
      - N8N_HOST=${DOMAIN}
      - N8N_PROTOCOL=https
      - WEBHOOK_URL=https://${DOMAIN}/
      - GENERIC_TIMEZONE=Europe/London
    volumes:
      - ${DATA_DIR}/n8n:/home/node/.n8n
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.n8n.rule=Host(`${DOMAIN}`)"
      - "traefik.http.routers.n8n.entrypoints=websecure"
      - "traefik.http.routers.n8n.tls.certresolver=letsencrypt"
      - "traefik.http.services.n8n.loadbalancer.server.port=5678"
    networks:
      - digital-office
    depends_on:
      - postgres

  # =============================================================================
  # MENSA (Knowledge Base)
  # =============================================================================
  postgres:
    image: pgvector/pgvector:pg16
    container_name: do-postgres
    restart: unless-stopped
    environment:
      - POSTGRES_USER=${POSTGRES_USER}
      - POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
      - POSTGRES_DB=${POSTGRES_DB}
    volumes:
      - ${DATA_DIR}/postgres:/var/lib/postgresql/data
      - ${INSTALL_DIR}/mensa/init.sql:/docker-entrypoint-initdb.d/init.sql
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER} -d ${POSTGRES_DB}"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - digital-office

  minio:
    image: minio/minio:latest
    container_name: do-minio
    restart: unless-stopped
    command: server /data --console-address ":9001"
    environment:
      - MINIO_ROOT_USER=${MINIO_ROOT_USER}
      - MINIO_ROOT_PASSWORD=${MINIO_ROOT_PASSWORD}
    volumes:
      - ${DATA_DIR}/minio:/data
    networks:
      - digital-office

  # =============================================================================
  # LOCAL AI
  # =============================================================================
  ollama:
    image: ollama/ollama:latest
    container_name: do-ollama
    restart: unless-stopped
    volumes:
      - ${DATA_DIR}/ollama:/root/.ollama
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]
    networks:
      - digital-office

  whisper:
    image: onerahmet/openai-whisper-asr-webservice:latest
    container_name: do-whisper
    restart: unless-stopped
    environment:
      - ASR_MODEL=medium
      - ASR_ENGINE=faster_whisper
    volumes:
      - ${DATA_DIR}/whisper:/root/.cache
    networks:
      - digital-office

  # =============================================================================
  # AGENT RUNTIME
  # =============================================================================
  agent-runtime:
    build:
      context: ${INSTALL_DIR}/agents
      dockerfile: Dockerfile
    container_name: do-agents
    restart: unless-stopped
    environment:
      - ANTHROPIC_BASE_URL=https://api.z.ai/api/anthropic
      - ANTHROPIC_API_KEY=${ZAI_API_KEY}
      - CLAUDE_OAUTH_TOKEN=${CLAUDE_OAUTH_TOKEN}
      - POSTGRES_URL=postgresql://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}
      - OLLAMA_HOST=http://ollama:11434
      - WHISPER_URL=http://whisper:9000
      - TWILIO_ACCOUNT_SID=${TWILIO_ACCOUNT_SID}
      - TWILIO_AUTH_TOKEN=${TWILIO_AUTH_TOKEN}
      - TWILIO_WHATSAPP_NUMBER=${TWILIO_WHATSAPP_NUMBER}
      - APPROVAL_PHONE_NUMBER=${APPROVAL_PHONE_NUMBER}
    volumes:
      - ${INSTALL_DIR}/agents:/app
      - ${DATA_DIR}/logs:/app/logs
    networks:
      - digital-office
    depends_on:
      postgres:
        condition: service_healthy
      ollama:
        condition: service_started

networks:
  digital-office:
    driver: bridge
COMPOSE

    log "Docker Compose configuration created"
}

# Create Mensa database schema
create_mensa_schema() {
    log "Creating Mensa database schema..."

    cat > "$INSTALL_DIR/mensa/init.sql" << 'SQL'
-- Digital Office: Mensa Knowledge Base Schema
-- The Company Brain

-- Enable extensions
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- =============================================================================
-- BUSINESS CONFIGURATION
-- =============================================================================

CREATE TABLE business_profile (
    id SERIAL PRIMARY KEY,
    services JSONB DEFAULT '[]',
    pricing JSONB DEFAULT '{}',
    hours JSONB DEFAULT '{}',
    policies TEXT[] DEFAULT '{}',
    tone_guidelines TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- =============================================================================
-- CONTACTS & LEADS
-- =============================================================================

CREATE TABLE contacts (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    organization TEXT,
    channels JSONB DEFAULT '{}',  -- {email, phone, whatsapp}
    preferences JSONB DEFAULT '{}',
    tags TEXT[] DEFAULT '{}',
    notes TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE leads (
    id SERIAL PRIMARY KEY,
    contact_id INT REFERENCES contacts(id) ON DELETE CASCADE,
    source_door TEXT NOT NULL,  -- whatsapp, phone, email, web
    status TEXT DEFAULT 'new',  -- new, qualified, proposal, won, lost
    score INT DEFAULT 0,
    next_step TEXT,
    assigned_agent TEXT,
    value_estimate DECIMAL(10,2),
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_leads_status ON leads(status);
CREATE INDEX idx_leads_source ON leads(source_door);

-- =============================================================================
-- INTERACTIONS & TASKS
-- =============================================================================

CREATE TABLE interactions (
    id SERIAL PRIMARY KEY,
    contact_id INT REFERENCES contacts(id) ON DELETE SET NULL,
    channel TEXT NOT NULL,
    direction TEXT NOT NULL,  -- inbound, outbound
    raw_payload_ref TEXT,     -- MinIO object key
    transcript_ref TEXT,
    summary TEXT,
    intent TEXT,
    urgency TEXT DEFAULT 'medium',
    sentiment TEXT,
    agent TEXT,
    trace_id TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_interactions_contact ON interactions(contact_id);
CREATE INDEX idx_interactions_trace ON interactions(trace_id);
CREATE INDEX idx_interactions_channel ON interactions(channel);

CREATE TABLE tasks (
    id SERIAL PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    owner_agent TEXT,
    status TEXT DEFAULT 'pending',
    due_at TIMESTAMP,
    dependencies INT[] DEFAULT '{}',
    approval_status TEXT,
    approved_by TEXT,
    approval_notes TEXT,
    trace_id TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_tasks_status ON tasks(status);
CREATE INDEX idx_tasks_agent ON tasks(owner_agent);

-- =============================================================================
-- KNOWLEDGE & CONTENT
-- =============================================================================

CREATE TABLE knowledge_docs (
    id SERIAL PRIMARY KEY,
    category TEXT NOT NULL,  -- sop, faq, template, policy, training
    title TEXT NOT NULL,
    content TEXT,
    embedding vector(1536),
    version INT DEFAULT 1,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_knowledge_category ON knowledge_docs(category);
CREATE INDEX idx_knowledge_embedding ON knowledge_docs USING ivfflat (embedding vector_cosine_ops) WITH (lists = 100);

CREATE TABLE artifacts (
    id SERIAL PRIMARY KEY,
    artifact_type TEXT NOT NULL,  -- email, contract, blog, social_post, lead_list
    title TEXT,
    drive_link TEXT,
    local_ref TEXT,
    version INT DEFAULT 1,
    created_by TEXT,
    approved_by TEXT,
    status TEXT DEFAULT 'draft',
    created_at TIMESTAMP DEFAULT NOW()
);

-- =============================================================================
-- LEARNING & IMPROVEMENT
-- =============================================================================

CREATE TABLE corrections (
    id SERIAL PRIMARY KEY,
    interaction_id INT REFERENCES interactions(id),
    task_id INT REFERENCES tasks(id),
    artifact_id INT REFERENCES artifacts(id),
    agent TEXT NOT NULL,
    original_output TEXT,
    corrected_output TEXT,
    correction_type TEXT,  -- tone, fact, policy, format
    notes TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_corrections_agent ON corrections(agent);

CREATE TABLE agent_reflections (
    id SERIAL PRIMARY KEY,
    agent TEXT NOT NULL,
    reflection TEXT,
    patterns_noticed TEXT[],
    improvements_suggested TEXT[],
    created_at TIMESTAMP DEFAULT NOW()
);

-- =============================================================================
-- APPROVAL QUEUE
-- =============================================================================

CREATE TABLE approval_queue (
    id SERIAL PRIMARY KEY,
    trace_id TEXT NOT NULL,
    agent TEXT NOT NULL,
    action_type TEXT NOT NULL,  -- send_message, send_email, create_contract, publish_content
    recipient TEXT,
    content_preview TEXT,
    full_content_ref TEXT,  -- MinIO key
    risk_flags TEXT[] DEFAULT '{}',
    status TEXT DEFAULT 'pending',  -- pending, approved, rejected, edited
    approved_by TEXT,
    approval_notes TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    decided_at TIMESTAMP
);

CREATE INDEX idx_approval_status ON approval_queue(status);
CREATE INDEX idx_approval_trace ON approval_queue(trace_id);

-- =============================================================================
-- HELPER FUNCTIONS
-- =============================================================================

-- Semantic search function
CREATE OR REPLACE FUNCTION search_knowledge(
    query_embedding vector(1536),
    match_threshold FLOAT DEFAULT 0.7,
    match_count INT DEFAULT 5
)
RETURNS TABLE (
    id INT,
    title TEXT,
    content TEXT,
    category TEXT,
    similarity FLOAT
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        k.id,
        k.title,
        k.content,
        k.category,
        1 - (k.embedding <=> query_embedding) AS similarity
    FROM knowledge_docs k
    WHERE 1 - (k.embedding <=> query_embedding) > match_threshold
    ORDER BY k.embedding <=> query_embedding
    LIMIT match_count;
END;
$$;

-- Insert initial business profile
INSERT INTO business_profile (services, pricing, tone_guidelines)
VALUES (
    '[]'::jsonb,
    '{}'::jsonb,
    'Professional, friendly, helpful. Use clear language. Avoid jargon.'
);
SQL

    log "Mensa schema created"
}

# Create agent runtime files
create_agent_runtime() {
    log "Creating agent runtime..."

    mkdir -p "$INSTALL_DIR/agents"

    # Dockerfile
    cat > "$INSTALL_DIR/agents/Dockerfile" << 'DOCKERFILE'
FROM python:3.11-slim

WORKDIR /app

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy agent code
COPY . .

# Run the agent service
CMD ["python", "-m", "uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
DOCKERFILE

    # Requirements
    cat > "$INSTALL_DIR/agents/requirements.txt" << 'REQUIREMENTS'
anthropic>=0.40.0
fastapi>=0.109.0
uvicorn>=0.27.0
httpx>=0.26.0
asyncpg>=0.29.0
pgvector>=0.2.4
pydantic>=2.5.0
python-multipart>=0.0.6
twilio>=8.10.0
openai>=1.10.0
REQUIREMENTS

    # Main application stub
    cat > "$INSTALL_DIR/agents/main.py" << 'PYTHON'
"""
Digital Office Agent Runtime
5 AI Employees working together
"""

from fastapi import FastAPI, HTTPException, Request
from pydantic import BaseModel
import os
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI(title="Digital Office", version="1.0.0")

# Health check
@app.get("/health")
async def health():
    return {"status": "healthy", "agents": ["jessica", "mensa", "rachel", "anna", "linda"]}

# Webhook endpoints for n8n integration
@app.post("/webhook/whatsapp/inbound")
async def whatsapp_inbound(request: Request):
    """Handle inbound WhatsApp messages from Twilio"""
    data = await request.form()
    logger.info(f"WhatsApp inbound: {data.get('From')} -> {data.get('Body', '')[:50]}")
    # TODO: Route to Jessica for classification
    return {"status": "received"}

@app.post("/webhook/email/inbound")
async def email_inbound(request: Request):
    """Handle inbound emails"""
    data = await request.json()
    logger.info(f"Email inbound: {data.get('from')}")
    # TODO: Route to Jessica for classification
    return {"status": "received"}

@app.post("/agents/jessica/intake")
async def jessica_intake(request: Request):
    """Jessica: Chief of Staff - intake and routing"""
    data = await request.json()
    # TODO: Implement Jessica's classification and routing
    return {"trace_id": "placeholder", "routed_to": "pending"}

@app.post("/agents/rachel/respond")
async def rachel_respond(request: Request):
    """Rachel: Reception - handle customer queries"""
    data = await request.json()
    # TODO: Implement Rachel's response generation
    return {"draft": "placeholder", "approval_required": True}

@app.post("/agents/anna/assist")
async def anna_assist(request: Request):
    """Anna: Personal Assistant - personal tasks"""
    data = await request.json()
    # TODO: Implement Anna's assistance
    return {"response": "placeholder"}

@app.post("/agents/linda/create")
async def linda_create(request: Request):
    """Linda: Marketing - content creation"""
    data = await request.json()
    # TODO: Implement Linda's content generation
    return {"artifact_link": "placeholder", "approval_required": True}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
PYTHON

    log "Agent runtime created"
}

# Configure firewall
configure_firewall() {
    log "Configuring firewall..."

    sudo ufw default deny incoming
    sudo ufw default allow outgoing
    sudo ufw allow ssh
    sudo ufw allow 80/tcp
    sudo ufw allow 443/tcp

    # Enable without prompting
    echo "y" | sudo ufw enable

    log "Firewall configured"
}

# Configure fail2ban
configure_fail2ban() {
    log "Configuring fail2ban..."

    sudo systemctl enable fail2ban
    sudo systemctl start fail2ban

    log "Fail2ban configured"
}

# Pull and prepare Ollama models
setup_ollama_models() {
    log "Setting up Ollama models (this may take a while)..."

    # Start ollama temporarily to pull models
    docker compose -f "$INSTALL_DIR/docker-compose.yml" up -d ollama

    # Wait for Ollama to be ready
    sleep 10

    # Pull models based on available RAM
    TOTAL_RAM=$(free -g | awk '/^Mem:/{print $2}')

    if [[ $TOTAL_RAM -ge 64 ]]; then
        info "Pulling Qwen 3 30B (large model for 64GB+ RAM)..."
        docker exec do-ollama ollama pull qwen3:30b || warn "Failed to pull qwen3:30b"
    elif [[ $TOTAL_RAM -ge 32 ]]; then
        info "Pulling Qwen 3 14B (medium model for 32GB RAM)..."
        docker exec do-ollama ollama pull qwen3:14b || warn "Failed to pull qwen3:14b"
    else
        info "Pulling Qwen 3 8B (small model for <32GB RAM)..."
        docker exec do-ollama ollama pull qwen3:8b || warn "Failed to pull qwen3:8b"
    fi

    # Vision model for OCR
    docker exec do-ollama ollama pull qwen2.5-vl:latest || warn "Failed to pull vision model"

    log "Ollama models ready"
}

# Print completion message
print_completion() {
    CONFIG_FILE="$HOME/.digital-office/config.env"

    cat << EOF

╔══════════════════════════════════════════════════════════════╗
║                                                              ║
║                    INSTALLATION COMPLETE                     ║
║                                                              ║
╚══════════════════════════════════════════════════════════════╝

${GREEN}[✓]${NC} Digital Office has been installed to: $INSTALL_DIR

${YELLOW}NEXT STEPS:${NC}

1. ${BLUE}Edit the configuration file:${NC}
   nano $CONFIG_FILE

   Fill in the REQUIRED fields:
   - DOMAIN (your domain name)
   - TWILIO credentials
   - Z.ai API key
   - Claude OAuth token
   - Dad's approval phone number

2. ${BLUE}Point your domain to this server:${NC}
   A record: ${DOMAIN:-your-domain.com} -> $(curl -s ifconfig.me)

3. ${BLUE}Start the services:${NC}
   cd $INSTALL_DIR
   source $CONFIG_FILE
   docker compose up -d

4. ${BLUE}Access n8n at:${NC}
   https://${DOMAIN:-your-domain.com}/

   Set up the approval workflow and WhatsApp webhooks.

5. ${BLUE}Configure Twilio webhooks:${NC}
   WhatsApp: https://${DOMAIN:-your-domain.com}/webhook/whatsapp/inbound
   Voice: Configure with Vapi.ai pointing to your domain

${YELLOW}DEVELOPMENT:${NC}

SSH into this server and use Claude Code to extend the agents:
   ssh user@$(curl -s ifconfig.me)
   cd $INSTALL_DIR/agents
   claude

${YELLOW}DOCUMENTATION:${NC}

- Architecture: $INSTALL_DIR/ARCHITECTURE.md
- Agent prompts: $INSTALL_DIR/agents/prompts/
- n8n workflows: Import from $INSTALL_DIR/n8n/

${GREEN}Your Digital Office is ready to be configured!${NC}

EOF
}

# Main installation flow
main() {
    info "Starting Digital Office installation..."
    echo ""

    check_requirements
    install_base
    install_docker
    install_claude_code
    create_directories
    generate_config
    create_docker_compose
    create_mensa_schema
    create_agent_runtime
    configure_firewall
    configure_fail2ban

    # Optional: Setup Ollama models (can be skipped with --skip-models)
    if [[ "$1" != "--skip-models" ]]; then
        setup_ollama_models
    fi

    print_completion
}

# Run main
main "$@"
