# AWG-MFI On-Premise Deployment Pack

This stack runs **100% locally** on an MFI's own Linux/Windows server with zero cloud or Supabase dependency.

## Services
- `postgres`: PostgreSQL 16 (Primary ACID database & Double-Entry Ledger)
- `redis`: Redis 7 (Rate-limiting, caching, BullMQ background workers)
- `minio`: Self-hosted S3-compatible object storage (KYC documents, receipts, brochures)
- `api`: NestJS REST + WebSocket API (`:3000/api/v1`, OpenAPI docs at `:3000/api/docs`)
- `admin_portal`: HQ & Branch Admin Web Portal (`:8080`)
- `caddy`: Local reverse proxy / TLS termination (`:80` / `:443`)

## Start
```powershell
Copy-Item .env.example .env
# Edit .env with strong local secrets
docker compose up -d --build
```

## Seed HQ + 2 Sample Branches (Douala & Yaoundé)
```powershell
docker exec awg-mfi-api npx ts-node prisma/seed.ts
```

## Backups
- Linux: `./backup/backup.sh`
- Windows: `./backup/backup.ps1`
