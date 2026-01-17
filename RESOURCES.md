# Digital Office - Curated Resource List

## Overview

Resources extracted from Aegis system, filtered for relevance to the Digital Office architecture.

---

## 1. SKILLS (11 relevant)

### Agent Operations

| Skill | Purpose | Maps To |
|-------|---------|---------|
| `email-triage` | Classify emails, extract actions, priority routing | Rachel |
| `marketing` | 17 sub-skills: copywriting, campaigns, outreach | Linda |
| `research` | Web research with AI synthesis | Linda/Mensa |
| `workflow` | Human-in-the-loop approval gates | n8n integration |
| `critique` | Multi-dimensional output validation | All agents (pre-send) |
| `plan` | HTN task decomposition | Jessica |

### Sales & Lead Gen (Linda)

| Skill | Command | Output |
|-------|---------|--------|
| `prospect` | `/prospect` | High-intent lead lists |
| `outbound` | `/outbound` | Cold email sequences |
| `agent-browser` | Browser automation | Form filling, data extraction |

### SSH Maintenance (Your Sessions)

| Skill | Command | Purpose |
|-------|---------|---------|
| `ralph` | `/ralph <task>` | Iterative task execution until tests pass |
| `code-reviewer` | Via agent | Code analysis, PR review |

---

## 2. AGENT TEMPLATES (4 relevant)

| Template | Use For | Key Capabilities |
|----------|---------|------------------|
| `researcher` | Linda base | Web search, synthesis, citations |
| `deep-researcher` | Linda (complex) | Multi-session, knowledge graph storage |
| `coordinator` | Jessica base | Multi-agent orchestration, fan-out/fan-in |
| `code-reviewer` | **SSH maintenance** | Code analysis, PR review, quality checks |

---

## 3. MCP SERVERS (11 relevant)

### Core Infrastructure

| Server | Key Tools | Agent |
|--------|-----------|-------|
| `vonage` | `whatsapp-send-text`, `SMS`, `outbound-voice-message` | Rachel/Anna |
| `google-workspace` | `gmail_*`, `calendar_*` | Rachel/Jessica |
| `postgres` | `query`, `execute` | Mensa |
| `ollama` | `chat_completion`, `run` | All (local tier) |

### Intelligence & Research

| Server | Key Tools | Agent |
|--------|-----------|-------|
| `graphiti` | `add_episode`, `search_nodes`, `search_facts` | Mensa |
| `memory` | `create_entities`, `search_nodes` | Mensa |
| `twitter` | `search_tweets`, `advanced_search` | Linda |

### Content & Output

| Server | Key Tools | Agent |
|--------|-----------|-------|
| `gdrive` | `gdrive_search`, `gsheets_update_cell` | Linda |
| `playwright` | Navigation, screenshots, form filling | Linda (fallback) |
| `telegram` | `SEND_MESSAGE` | Alerts to dad |

### SSH Maintenance (Your Dev Sessions)

| Server | Key Tools | Purpose |
|--------|-----------|---------|
| `annas-archive` | `search`, `download` | Book/document research during dev |

---

## 4. AEGIS MODULES (13 relevant)

### Core Runtime

| Module | Path | Purpose |
|--------|------|---------|
| `llm` | `aegis/llm/` | Model routing (Local → GLM → Claude) |
| `agents` | `aegis/agents/` | Agent framework + critic validation |
| `workflows` | `aegis/workflows/` | LangGraph-style workflow engine |
| `planning` | `aegis/planning/` | HTN task decomposition |
| `memory` | `aegis/memory/` | Episodic + knowledge graph |
| `orchestration` | `aegis/orchestration/` | Multi-agent coordination |

### Communication

| Module | Path | Purpose |
|--------|------|---------|
| `whatsapp` | `aegis/whatsapp/` | WhatsApp handler + Claude sessions |
| `vonage` | `aegis/vonage/` | Voice/SMS/WhatsApp via Vonage |
| `email` | `aegis/email/` | Email processing pipeline |
| `calendar` | `aegis/calendar/` | Appointment management |
| `notifications` | `aegis/notifications/` | Multi-channel alerts |

### Business

| Module | Path | Purpose |
|--------|------|---------|
| `pipeline` | `aegis/pipeline/` | Lead/sales tracking |
| `content` | `aegis/content/` | Content generation |
| `sentiment` | `aegis/sentiment/` | Customer message analysis |

### SSH Maintenance (Your Dev Sessions)

| Module | Path | Purpose |
|--------|------|---------|
| `ralph` | `aegis/ralph/` | Iterative task execution |

---

## 5. HOOKS (6 relevant)

| Hook | Purpose | Trigger |
|------|---------|---------|
| `notification-handler.sh` | Forward alerts to WhatsApp/Telegram | Notification events |
| `cost-tracker.sh` | Track API spend per agent | PostToolUse |
| `budget-check.py` | Enforce spending limits | PreToolUse |
| `episodic-recorder.py` | Log decisions for learning | PostToolUse |
| `quality-gate.sh` | Validate outputs before sending | Stop |
| `critic-validator.py` | Run critic on content | PreToolUse |

---

## 6. WORKFLOWS (2 relevant)

| Workflow | File | Purpose |
|----------|------|---------|
| `research.py` | Iterative research with refinement | Linda deep research |
| `marketing_campaign.py` | Multi-step campaign execution | Linda campaigns |

---

## 7. EXISTING WHATSAPP IMPLEMENTATION

**Location:** `aegis/whatsapp/`

**Already supports:**
- Two-way messaging via Vonage
- Claude session management
- Webhook handlers (inbound/status)
- Commands: `task:`, `continue:`, `status`, `sessions`

**Adaptation needed:**
- Add business number routing (Twilio)
- Integrate approval flow via n8n
- Add Rachel/Anna agent routing

---

## 8. MODEL ROUTING (Pre-configured)

```
┌─────────────────────────────────────────────────┐
│              REQUEST CLASSIFICATION              │
└─────────────────────────────────────────────────┘
                       │
       ┌───────────────┼───────────────┐
       ▼               ▼               ▼
   LOCAL            GLM-4.7         CLAUDE
   Qwen 3           via Z.ai        OAuth

   • Classification   • Content       • Contracts
   • OCR/parsing      • Lead enrich   • "Dad's voice"
   • Summarization    • Tool use      • Sensitive

   FREE              ~FREE           Subscription
```

**Config location:** `~/.claude/settings.json`

---

## 9. AGENT → RESOURCE MAPPING

| Agent | Skills | MCP Servers | Modules |
|-------|--------|-------------|---------|
| **Jessica** | plan, workflow | postgres, google-workspace | orchestration, planning |
| **Mensa** | - | postgres, graphiti, memory | memory |
| **Rachel** | email-triage, critique | vonage, google-workspace | whatsapp, email, calendar |
| **Anna** | research, critique | vonage (Clawd.bot) | whatsapp, memory |
| **Linda** | marketing, prospect, outbound, agent-browser | twitter, gdrive | pipeline, content |

---

## 10. INSTALLATION COMPONENTS

### From Aegis (copy to new server)

```
aegis/
├── llm/              # Model routing
├── agents/           # Agent framework
├── workflows/        # Workflow engine
├── planning/         # HTN decomposition
├── memory/           # Knowledge storage
├── orchestration/    # Multi-agent
├── whatsapp/         # WhatsApp handler
├── vonage/           # Vonage integration
├── email/            # Email processing
├── calendar/         # Calendar ops
├── notifications/    # Alerts
├── pipeline/         # Sales tracking
├── content/          # Content gen
└── sentiment/        # Message analysis
```

### New Infrastructure

```
docker-compose.yml
├── n8n              # Approval workflows
├── postgres         # Mensa DB (+ pgvector)
├── ollama           # Local Qwen 3
├── whisper          # Transcription
└── traefik          # Reverse proxy + SSL
```

### External Services

- Twilio (WhatsApp Business + Voice)
- Vapi.ai (Voice synthesis)
- Clawd.bot (Personal WhatsApp)
- Z.ai (GLM-4.7 API)
- Claude OAuth (Premium tier)
