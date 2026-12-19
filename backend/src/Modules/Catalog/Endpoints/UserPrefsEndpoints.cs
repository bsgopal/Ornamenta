using System.Data;
using System.Text.Json;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

/// <summary>
/// Per-user preferences backed by <c>platform.user_prefs</c>.
///
/// Theme, font scale, business type, recent searches and consent used to live
/// in browser local storage. The only thing still kept there is the auto-login
/// session, so these now round-trip through the database like everything else.
/// </summary>
public static class UserPrefsEndpoints
{
    public static IEndpointRouteBuilder MapUserPrefsEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var me = endpoints.MapGroup("/api/v1/me/prefs").RequireAuthorization();

        me.MapGet("", async (CatalogDbContext db, ICurrentUser current, CancellationToken ct) =>
        {
            if (!db.Database.IsRelational()) return Results.Ok(new UserPrefsDto("{}"));

            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var conn = db.Database.GetDbConnection();
            var close = conn.State != ConnectionState.Open;
            if (close) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "SELECT prefs::text FROM platform.user_prefs WHERE tenant_id = @t AND user_id = @u";
                ErpSql.AddParam(cmd, "t", current.TenantId);
                ErpSql.AddParam(cmd, "u", current.UserId);
                var raw = await cmd.ExecuteScalarAsync(ct) as string;
                return Results.Ok(new UserPrefsDto(string.IsNullOrWhiteSpace(raw) ? "{}" : raw));
            }
            finally
            {
                if (close) await conn.CloseAsync();
            }
        });

        me.MapPut("", async (
            SaveUserPrefsRequest body,
            CatalogDbContext db,
            ICurrentUser current,
            ITenantContext tenant,
            IRealtimeEventPublisher realtime,
            TimeProvider clock,
            CancellationToken ct) =>
        {
            var payload = body.Prefs is { ValueKind: not JsonValueKind.Undefined and not JsonValueKind.Null } p
                ? p.GetRawText()
                : "{}";

            using var doc = JsonDocument.Parse(payload);
            if (doc.RootElement.ValueKind != JsonValueKind.Object)
                throw DomainException.Validation("prefs", "Preferences must be a JSON object.");
            if (payload.Length > 256_000)
                throw DomainException.Validation("prefs", "Preferences are too large (256 KB max).");

            if (db.Database.IsRelational())
            {
                await ErpSchemaBootstrap.EnsureAsync(db, ct);
                var conn = db.Database.GetDbConnection();
                var close = conn.State != ConnectionState.Open;
                if (close) await conn.OpenAsync(ct);
                try
                {
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = """
                        INSERT INTO platform.user_prefs (tenant_id, user_id, prefs, updated_at)
                        VALUES (@t, @u, CAST(@p AS jsonb), @now)
                        ON CONFLICT (tenant_id, user_id) DO UPDATE SET
                            prefs = EXCLUDED.prefs,
                            updated_at = EXCLUDED.updated_at;
                        """;
                    ErpSql.AddParam(cmd, "t", current.TenantId);
                    ErpSql.AddParam(cmd, "u", current.UserId);
                    ErpSql.AddParam(cmd, "p", payload);
                    ErpSql.AddParam(cmd, "now", clock.GetUtcNow().UtcDateTime);
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                finally
                {
                    if (close) await conn.CloseAsync();
                }
            }

            using var prefsDocument = JsonDocument.Parse(payload);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.UserPrefsUpdated,
                new { userId = current.UserId, prefs = prefsDocument.RootElement.Clone() },
                new RealtimeAudience(UserId: current.UserId),
                CancellationToken.None);

            return Results.Ok(new UserPrefsDto(payload));
        });

        return endpoints;
    }
}

/// <summary>The stored preferences as a JSON object encoded in a string.</summary>
public sealed record UserPrefsDto(string Prefs);

public sealed record SaveUserPrefsRequest(JsonElement? Prefs);
