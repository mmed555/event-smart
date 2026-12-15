<div align="center">

# Smart Event (Eviq)

### AI-Powered Multi-Sided Event Management, Recommendation & Logistics Marketplace

[![Node.js](https://img.shields.io/badge/Backend-Node.js%20%7C%20Express%20%7C%20Prisma-339933?style=flat-square&logo=node.js&logoColor=white)](./backend)
[![Python](https://img.shields.io/badge/AI%20Service-Python%20%7C%20FastAPI-009688?style=flat-square&logo=fastapi&logoColor=white)](./ai-service)
[![React](https://img.shields.io/badge/Web-React%2018%20%7C%20TypeScript%20%7C%20Vite-61DAFB?style=flat-square&logo=react&logoColor=black)](./frontend)
[![Flutter](https://img.shields.io/badge/Mobile-Flutter%20%7C%20Dart-02569B?style=flat-square&logo=flutter&logoColor=white)](./mobile)
[![MySQL](https://img.shields.io/badge/Database-MySQL%208.0-4479A1?style=flat-square&logo=mysql&logoColor=white)](./backend/prisma)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=flat-square)](./LICENSE)

**A unified B2B2C event ecosystem connecting Attendees, Event Organizers, Execution Vendors, and Platform Administrators through bilingual AI discovery, automated logistics planning, RFQ procurement, and real-time anti-replay QR gate operations.**

[Quick Start & Setup Guide](./SETUP.md) • [System Architecture](./docs/ARCHITECTURE.md) • [Product Requirements](./docs/PRD.md) • [Security Policy](./SECURITY.md)

</div>

---

## Overview

Traditional event workflows are fragmented across disconnected ticketing portals, spreadsheets, manual vendor negotiations, and slow gate check-ins. **Smart Event (Eviq)** unifies the entire lifecycle into a single platform:

- **B2C Consumer Experience:** Bilingual (Arabic & English) conversational AI event discovery, hybrid personalized recommendations, instant ticket checkout, and cryptographically signed digital QR passes.
- **B2B Commercial Marketplace:** Event creation, agenda & speaker management, AI-assisted logistics equipment estimation, Request for Quotation (RFQ) publishing, competitive vendor bidding, contract awarding, and execution tracking.
- **Real-Time Gate Operations:** Atomic anti-replay QR verification (`< 1s`) with live Socket.IO attendance telemetry across Web and Mobile.

---

## System Architecture

Smart Event uses a **Modular Monolith** core (`backend/`) paired with an isolated **AI Microservice** (`ai-service/`) and multi-platform clients (`frontend/` Web & `mobile/` Flutter).

```mermaid
flowchart LR
  Web["React Web App<br/>(frontend/ :5173)"] -->|"REST /api/v1 & Socket.IO"| API["Node.js Modular Monolith<br/>(backend/ :5000)"]
  Mob["Flutter Mobile App<br/>(mobile/)"] -->|"REST /api/v1 & Socket.IO"| API
  API -->|"Prisma ORM"| DB[("MySQL 8.0<br/>6 Schema Domains")]
  API -.->|"Advisory Only<br/>/internal/v1"| AI["FastAPI AI Microservice<br/>(ai-service/ :8000)"]
  AI -.->|"Optional LLM<br/>Local / OpenRouter / Gemini"| LLM["External LLM Fallback"]
```

### The Golden Rule of AI Architecture ([ADR-0002](./docs/adr/0002-ai-advisory-rule.md))
The AI Microservice has **no direct database write authority**. All AI outputs (conversational slot extraction, recommendations, logistics equipment plans, vendor match scores) are strictly **advisory suggestions** validated by the Node.js Backend and confirmed explicitly by the user—with automatic graceful fallback to SQL keyword search if the AI service is unavailable.

---

## Platform Showcase

### Web Platform & AI Workflows

| Organizer Dashboard | AI Logistics Planner (Convert to RFQ) |
|---|---|
| ![Organizer Dashboard](./assets/screenshots/organizer-dashboard.png) | ![AI Logistics Planner](./assets/screenshots/ai-logistics-planner.png) |

| Bilingual AI Assistant (Arabic RTL & English) | Competitive Vendor RFQ Quotations |
|---|---|
| ![AI Assistant Arabic](./assets/screenshots/ai-assistant-arabic.png) | ![RFQ Quotations](./assets/screenshots/rfq-quotations.png) |

| Ticket Booking & Cryptographic QR Pass | Gate QR Anti-Replay Rejection |
|---|---|
| ![Ticket Booking QR](./assets/screenshots/ticket-booking-qr.png) | ![Gate QR Rejected](./assets/screenshots/gate-qr-rejected.png) |

### Mobile Application (Flutter — Android)

<div align="center">

| Attendee QR Wallet | Live Gate QR Scanner | Vendor KYC Verification |
|---|---|---|
| <img src="./assets/screenshots/mobile-qr-wallet.png" width="240" alt="Mobile QR Wallet" /> | <img src="./assets/screenshots/mobile-gate-scanner.png" width="240" alt="Mobile Gate Scanner" /> | <img src="./assets/screenshots/mobile-vendor-kyc.png" width="240" alt="Mobile Vendor KYC" /> |

</div>

---

## User Roles & Capabilities

| Role | Key Capabilities |
|---|---|
| **Attendee** | Conversational AI search (AR/EN), personalized event feed, ticket booking, digital QR wallet, reviews & notifications |
| **Organizer** | Event lifecycle management, speakers & sponsors, AI Logistics Planner, RFQ publishing & bid awarding, live QR gate check-in |
| **Vendor (Execution Company)** | Protected KYC document onboarding, open RFQ discovery, quotation bidding, service order execution & dispute resolution |
| **Admin** | Event approval queue, vendor KYC verification, user/RBAC governance, platform analytics & dispute arbitration |

---

## Technology Stack

| Layer | Technologies |
|---|---|
| **Frontend Web** | React 18, TypeScript, Vite, Tailwind CSS, Socket.IO Client, Lucide Icons |
| **Mobile App** | Flutter, Dart, Provider/HTTP Live API Client, Mobile QR Scanner |
| **Core Backend** | Node.js, Express.js, TypeScript, Prisma ORM, Zod, JWT + RBAC, Socket.IO |
| **AI Microservice** | Python 3.11+, FastAPI, Pydantic, scikit-learn / NumPy / Pandas, Local NLP + OpenRouter / Gemini |
| **Database** | MySQL 8.0 (3NF schema across Identity, Events, Ticketing, Marketplace, Interactions, AI Logs) |

---

## Repository Structure

```text
event-smart/
├── frontend/               # React + TypeScript + Vite web application
├── backend/                # Node.js + Express + Prisma modular monolith API
├── ai-service/             # Python + FastAPI AI/NLP & recommendation microservice
├── mobile/                 # Flutter cross-platform mobile application
├── assets/screenshots/     # Platform showcase screenshots (Web & Mobile)
├── docs/                   # PRD, System Architecture, Roadmap, and ADRs
├── start-all.bat           # One-click Windows launcher (AI + Backend + Frontend)
├── SETUP.md                # Step-by-step installation, env, seed & run guide
├── SECURITY.md             # Security controls, RBAC, QR anti-replay & KYC vault
└── LICENSE                 # MIT License
```

---

## Quick Start

Follow the complete step-by-step instructions in **[SETUP.md](./SETUP.md)** to configure MySQL, `.env` files, Prisma migrations, demo seed accounts, and run all services.

**Windows One-Click Launch** *(after initial DB & `.env` setup)*:
```bat
start-all.bat
```

| Service | Local URL | Interactive Docs |
|---|---|---|
| **Frontend Web** | `http://localhost:5173` | — |
| **Backend API** | `http://localhost:5000/api/v1` | `http://localhost:5000/api/docs` |
| **AI Microservice** | `http://127.0.0.1:8000/internal/v1` | `http://127.0.0.1:8000/docs` |

---

## Documentation

- **[SETUP.md](./SETUP.md)** — Full local installation, environment variables, demo accounts, test commands & troubleshooting
- **[docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md)** — System topology, 3NF database domains, REST & Socket.IO contracts
- **[docs/PRD.md](./docs/PRD.md)** — Product requirements, user stories & screen inventory
- **[docs/adr/](./docs/adr/)** — Architecture Decision Records
- **[SECURITY.md](./SECURITY.md)** — Authentication, RBAC, cryptographic QR check-in & KYC privacy

---

<div align="center">

**Smart Event (Eviq)** — Graduation Project

</div>
