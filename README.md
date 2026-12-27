# AWG-MFI Multi-Branch On-Premise Platform

Self-hosted, white-label Microfinance Institution (MFI) platform modeled on the **Alpha Wolf Goals (`alpha-wolf`)** native experience—adapted strictly for **single-currency MFI savings, goals, loans, insurance, daily field collectors, and multi-branch HQ vs. Branch administration** with **zero Supabase dependency**.

See [PROJECT_PLAN.md](./PROJECT_PLAN.md) for the complete architecture, multi-branch isolation matrix, goal creation flow, and verification checklist.

## Monorepo Layout

| Path | Description | Tech Stack |
| :--- | :--- | :--- |
| [`backend/`](./backend) | Self-hosted REST + WebSocket API, Double-Entry Ledger, Interest Accrual Workers | NestJS, TypeScript, Prisma, PostgreSQL 16, Redis/BullMQ, Socket.IO |
| [`apps/client_app/`](./apps/client_app) | MFI Client Native App (iOS & Android) — Goals with linked Savings Products, Single-Currency Wallet + QR, Loans, Insurance, Tim AI, Education | Flutter 3.47, Riverpod, GoRouter, Dio, Hive, `local_auth`, EN/FR |
| [`apps/admin_portal/`](./apps/admin_portal) | Multi-Branch Admin & Operations Portal — HQ All-Branches Consolidated vs. Branch-Locked Operations | React, TypeScript, Vite, Tailwind CSS, Recharts |
| [`apps/collector_app/`](./apps/collector_app) | MFI Daily Collector Native App — Offline-first route sheet, QR lookup, float cap, ESC/POS receipts, EOD handover | Flutter 3.47, Riverpod, Dio, Hive, `local_auth`, ESC/POS |
| [`deploy/`](./deploy) | One-command On-Premise Docker deployment pack, Caddy TLS proxy, backup scripts | Docker Compose, PostgreSQL 16, Redis 7, MinIO, Caddy |

## Quick Start

### 1. Backend API & Tests
```powershell
cd backend
npm install
npx prisma generate
npm run build
npm test
```

### 2. Admin Portal (Web)
```powershell
cd apps/admin_portal
npm install
npm run build
npm run dev
```

### 3. MFI Client Native App (Flutter)
```powershell
cd apps/client_app
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

### 4. MFI Daily Collector Native App (Flutter)
```powershell
cd apps/collector_app
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

### 5. On-Premise Docker Stack
```powershell
cd deploy
Copy-Item .env.example .env
docker compose up -d --build
```
