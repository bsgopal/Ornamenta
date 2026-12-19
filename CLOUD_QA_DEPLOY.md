# Ornamenta Cloud QA Deployment Guide (Free Tier)

Stack: **Vercel (Frontend)** + **Render Free (Backend .NET 10 Docker)** + **Neon Free (PostgreSQL)**

## 1. Database — Neon Free (PostgreSQL)
1. Go to https://neon.tech → create a free project and database (`jewelryb2b`).
2. Copy the PostgreSQL connection string (`Host=...;Port=5432;Database=jewelryb2b;Username=...;Password=...;Ssl Mode=Require;Trust Server Certificate=true`).
3. From your laptop (one time), run `DatabaseMigrator` to create all 8 schemas, extensions (`citext`, `pg_trgm`), and search indexes:
   ```powershell
   dotnet run --project backend/tools/DatabaseMigrator/DatabaseMigrator.csproj -- migrate --connection "Host=<NEON_HOST>;Port=5432;Database=jewelryb2b;Username=<USER>;Password=<PASS>;Ssl Mode=Require;Trust Server Certificate=true"
   ```

## 2. Backend — Render Free (Web Service / Docker)
1. Go to https://render.com → **New** → **Blueprint** (or **Web Service**) → select `bsgopal/Ornamenta`.
   - Render detects `render.yaml` (`backend/Dockerfile`, free plan, `/health/live` health check).
2. Set these required Environment Variables in Render:
   - `ConnectionStrings__Postgres` = your Neon connection string (`Host=...;Ssl Mode=Require;Trust Server Certificate=true`)
   - `Cors__AllowedOrigins__0` = your Vercel URL (e.g. `https://ornamenta.vercel.app`)
   - *(Already configured in `render.yaml`: `ASPNETCORE_ENVIRONMENT=Production`, `Jwt__AllowEphemeralKey=true`, `Otp__FixedCode=123456`, `Bootstrap__SuperAdminPhone=9345578103`)*
3. Deploy and copy your Render HTTPS URL (e.g. `https://ornamenta-api.onrender.com`).
   - Super Admin login **`9345578103`** with OTP **`123456`** is auto-created on first startup if no active admin exists.

## 3. Frontend — Vercel Free (Flutter Web)
1. Go to https://vercel.com → **Add New Project** → import `bsgopal/Ornamenta`.
2. Set **Root Directory** to `ecommerce_app`.
   - `vercel.json` and `vercel_build.sh` are auto-detected.
3. Add Environment Variable:
   - `API_BASE_URL` = `https://ornamenta-api.onrender.com` *(your Render URL, no trailing slash)*
4. Click **Deploy**.
5. Once deployed, copy the Vercel URL and make sure it matches `Cors__AllowedOrigins__0` in Render.

## 4. Android QA `.apk` (No Local Android Studio Required)
1. In GitHub (`bsgopal/Ornamenta`), open **Actions** → **Build QA Android APK** → **Run workflow**.
2. Enter your Render URL (e.g. `https://ornamenta-api.onrender.com`).
3. Download the `ornamenta-qa-apk` artifact (`app-release.apk`) and share it with QA testers.
