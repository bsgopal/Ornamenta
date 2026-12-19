# Chirag Associates — Jewellery B2B

## Run locally

Start PostgreSQL first. The API's development connection string is configured
for `localhost:5432` with database `jewelryb2b` (see
`backend/src/Api/appsettings.json`).

From the repository root, start the API in one terminal:

```powershell
dotnet run --project .\backend\src\Api\Api.csproj
```

In a second terminal, start the Flutter web application:

```powershell
Set-Location .\ecommerce_app
flutter pub get
flutter run -d chrome
```

On Web, the Flutter app derives the API host from the browser URL and uses port
`5080`; authenticated realtime events use the same host over WebSocket at
`/api/v1/realtime`. For access from another device on the LAN, open the app
using the host machine's LAN IP and make sure API port `5080` is allowed through
the host firewall. The API development launch profile listens on all interfaces
for this purpose.

To serve the Flutter web app to other LAN devices, use:

```powershell
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 3002
```

Then open `http://<host-lan-ip>:3002` from the other device. Backend media URLs
are resolved against that same host, including older links saved with a
loopback address.

## Realtime updates

The API publishes action-specific events after successful database writes.
Product and stock changes, orders, shop-state and Home Builder/banner changes,
account profiles, addresses, and per-user preferences are sent over the
authenticated WebSocket. Buyer cancellations are written through the order API;
the response updates the current screen and the full order snapshot is broadcast
to other connected screens.
Screens still load their initial data through the API when opened; changes
arriving while they are open are applied from the WebSocket payload, without a
follow-up REST refresh. The client matches event types exactly.
