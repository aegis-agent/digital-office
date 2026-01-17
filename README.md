# Digital Office

**5 AI Employees • WhatsApp-First • Self-Hosted**

A private AI team for your business, running entirely on your own infrastructure.

## Quick Install

```bash
curl -fsSL https://raw.githubusercontent.com/aegis-agent/digital-office/main/install.sh | bash
```

Or with wget:
```bash
wget -qO- https://raw.githubusercontent.com/aegis-agent/digital-office/main/install.sh | bash
```

## What You Get

| Employee | Role | What They Do |
|----------|------|--------------|
| **Jessica** | Chief of Staff | Routes every inquiry, assigns work, ensures nothing falls through |
| **Mensa** | Company Brain | Stores prices, services, FAQs, customer history |
| **Rachel** | Reception + Legal | Answers phone/WhatsApp, books appointments, flags contracts |
| **Anna** | Personal Assistant | Drafts in your voice, captures notes, learns how you think |
| **Linda** | Marketing | Creates content, finds leads, manages campaigns |

## Prerequisites

- Fresh Ubuntu 24.04 LTS server (Hetzner AX41-NVMe recommended: ~£65/mo)
- At least 32GB RAM (64GB recommended for local Qwen 3 30B)
- 200GB+ SSD storage
- Root or sudo access

## Post-Installation

1. **Edit configuration**: `nano ~/.digital-office/config.env`
2. **Fill in required fields** (Twilio, Z.ai, domain, etc.)
3. **Start services**: `cd /opt/digital-office && docker compose up -d`
4. **Set up n8n workflows** at `https://your-domain.com/`
5. **Configure Twilio webhooks** to point to your server

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         INGRESS                                 │
├─────────────────────────────────────────────────────────────────┤
│  Personal WhatsApp ──► Anna                                     │
│  Business WhatsApp ──► n8n ──► Jessica ──► Rachel/Linda         │
│  Phone Calls ────────► Vapi ──► n8n ──► Jessica                 │
│  Email ──────────────► n8n ──► Jessica                          │
└─────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│                      THE VAULT (Your Server)                    │
├─────────────────────────────────────────────────────────────────┤
│  n8n ──────────── Approval workflows, webhook routing           │
│  Mensa (Postgres) ─ Knowledge base with vector search           │
│  Ollama ────────── Local AI (Qwen 3 for classification/OCR)     │
│  Agent Runtime ─── 5 AI employees (Claude Agent SDK)            │
│  Whisper ───────── Transcription for voice notes/calls          │
└─────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│                      MODEL ROUTING                              │
├─────────────────────────────────────────────────────────────────┤
│  LOCAL (FREE)     │  WORKHORSE (~FREE)  │  PREMIUM              │
│  Qwen 3           │  GLM-4.7 via Z.ai   │  Claude via OAuth     │
│  • Classification │  • Content drafts   │  • Contracts          │
│  • OCR/parsing    │  • Lead enrichment  │  • "Your voice"       │
│  • Summarization  │  • Tool execution   │  • Sensitive comms    │
└─────────────────────────────────────────────────────────────────┘
```

## Estimated Costs

| Item | Monthly |
|------|---------|
| VPS (Hetzner AX41) | ~£65 |
| Claude Max subscription | ~£90-180 |
| Twilio (voice + WhatsApp) | ~£30-50 |
| Z.ai (GLM-4.7) | ~Free (existing plan) |
| **Total** | **~£185-295** |

## Development & Maintenance

SSH into the server and use Claude Code to extend the system:

```bash
ssh user@your-server
cd /opt/digital-office/agents
claude  # Opens Claude Code with full context
```

## Files

```
/opt/digital-office/
├── docker-compose.yml     # All services
├── agents/                # Agent runtime code
│   ├── main.py           # FastAPI server
│   ├── prompts/          # Agent system prompts
│   └── tools/            # Custom tools
├── mensa/                 # Database
│   └── init.sql          # Schema
├── config/               # Configuration
└── scripts/              # Utility scripts

~/.digital-office/
└── config.env            # Your secrets (fill this in!)
```

## Security

- All data stays on your server (EU datacentre)
- Customer data never trains external AI
- Credentials stored in `~/.digital-office/config.env` (chmod 600)
- UFW firewall + fail2ban enabled by default
- SSH key-only access recommended

## License

Private use. Built on Claude Agent SDK.
