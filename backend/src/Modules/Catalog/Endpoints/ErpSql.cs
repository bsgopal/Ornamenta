using System.Data;
using System.Data.Common;
using System.Text.Json;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

public sealed record OrderNumberConfig(
    string CustomerOrderPattern,
    string CustomerOrderPrefix,
    string CustomOrderPattern,
    string CustomOrderPrefix,
    string KaarigarOrderPattern,
    string KaarigarOrderPrefix,
    string ErpOrderPattern,
    string ErpOrderPrefix,
    int ErpOrderSeqDigits,
    int ErpOrderStartSeq,
    string ErpOrderResetScope);

public static class OrderNumberGenerator
{
    public static readonly OrderNumberConfig DefaultConfig = new(
        CustomerOrderPattern: "{PREFIX}-{YYYY}-{RAND}",
        CustomerOrderPrefix: "ORD",
        CustomOrderPattern: "{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}",
        CustomOrderPrefix: "CORD",
        KaarigarOrderPattern: "{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}",
        KaarigarOrderPrefix: "WO",
        ErpOrderPattern: "{PREFIX}-{YY}{MM}{DD}-{SEQ}",
        ErpOrderPrefix: "ERP",
        ErpOrderSeqDigits: 4,
        ErpOrderStartSeq: 1,
        ErpOrderResetScope: "daily");

    public static string CleanCode(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return "";
        return new string(raw.Trim().Where(char.IsLetterOrDigit).ToArray()).ToUpperInvariant();
    }

    public static string BuildCodeToken(string? raw, string fallback = "GEN")
    {
        var cleaned = CleanCode(raw);
        if (string.IsNullOrEmpty(cleaned)) return fallback;
        if (cleaned.Length >= 20) return cleaned[^6..];
        return cleaned.Length > 8 ? cleaned[^8..] : cleaned;
    }

    public static string FormatPattern(
        string? pattern,
        string? prefix,
        string fallbackPrefix,
        DateTime utcNow,
        string? customerId = null,
        string? kaarigarId = null,
        int? seq = null,
        int seqDigits = 4,
        int randDigits = 4)
    {
        var activePattern = string.IsNullOrWhiteSpace(pattern) ? "{PREFIX}-{YYYY}-{RAND}" : pattern.Trim();
        var cleanPrefix = CleanCode(prefix);
        if (string.IsNullOrEmpty(cleanPrefix)) cleanPrefix = CleanCode(fallbackPrefix);
        var custTag = string.IsNullOrWhiteSpace(customerId) ? "" : BuildCodeToken(customerId, "CUST");
        var kaarigarTag = string.IsNullOrWhiteSpace(kaarigarId) ? "" : BuildCodeToken(kaarigarId, "KAR");
        var len = Math.Clamp(randDigits, 2, 12);
        var rand = Guid.NewGuid().ToString("N")[..len].ToUpperInvariant();
        var digits = Math.Clamp(seqDigits, 2, 10);
        var seqText = (seq ?? 1).ToString().PadLeft(digits, '0');

        var result = activePattern
            .Replace("{PREFIX}", cleanPrefix, StringComparison.Ordinal)
            .Replace("{CUSTID}", custTag, StringComparison.Ordinal)
            .Replace("{KAARIGARID}", kaarigarTag, StringComparison.Ordinal)
            .Replace("{YYYY}", utcNow.ToString("yyyy"), StringComparison.Ordinal)
            .Replace("{YY}", utcNow.ToString("yy"), StringComparison.Ordinal)
            .Replace("{MM}", utcNow.ToString("MM"), StringComparison.Ordinal)
            .Replace("{DD}", utcNow.ToString("dd"), StringComparison.Ordinal)
            .Replace("{HH}", utcNow.ToString("HH"), StringComparison.Ordinal)
            .Replace("{mm}", utcNow.ToString("mm"), StringComparison.Ordinal)
            .Replace("{ss}", utcNow.ToString("ss"), StringComparison.Ordinal)
            .Replace("{SEQ}", seqText, StringComparison.Ordinal)
            .Replace("{RAND}", rand, StringComparison.Ordinal);

        while (result.Contains("--", StringComparison.Ordinal))
            result = result.Replace("--", "-", StringComparison.Ordinal);
        result = result.Trim('-');
        return string.IsNullOrWhiteSpace(result) ? $"{cleanPrefix}-{rand}" : result.ToUpperInvariant();
    }

    public static string GenerateCustomerFacingOrderNumber(
        DateTime utcNow, string? pattern = null, string? prefix = null, int? seq = null, int seqDigits = 4)
        => FormatPattern(
            string.IsNullOrWhiteSpace(pattern) ? DefaultConfig.CustomerOrderPattern : pattern,
            prefix ?? DefaultConfig.CustomerOrderPrefix,
            DefaultConfig.CustomerOrderPrefix,
            utcNow,
            seq: seq,
            seqDigits: seqDigits,
            randDigits: 6);

    public static string GenerateCustomOrderNumber(
        string? customerId, DateTime utcNow, string? pattern = null, string? prefix = null, int? seq = null, int seqDigits = 4)
        => FormatPattern(
            string.IsNullOrWhiteSpace(pattern) ? DefaultConfig.CustomOrderPattern : pattern,
            prefix ?? DefaultConfig.CustomOrderPrefix,
            DefaultConfig.CustomOrderPrefix,
            utcNow,
            customerId: string.IsNullOrWhiteSpace(customerId) ? "CUST" : customerId,
            seq: seq,
            seqDigits: seqDigits,
            randDigits: 4);

    public static string GenerateWorkshopOrderNumber(
        string? kaarigarId, string? customerId, DateTime utcNow, string? pattern = null, string? prefix = null, int? seq = null, int seqDigits = 4)
        => FormatPattern(
            string.IsNullOrWhiteSpace(pattern) ? DefaultConfig.KaarigarOrderPattern : pattern,
            prefix ?? DefaultConfig.KaarigarOrderPrefix,
            DefaultConfig.KaarigarOrderPrefix,
            utcNow,
            customerId: customerId,
            kaarigarId: string.IsNullOrWhiteSpace(kaarigarId) ? "KAR" : kaarigarId,
            seq: seq,
            seqDigits: seqDigits,
            randDigits: 3);

    public static string GenerateErpOrderNumber(
        int seq, DateTime utcNow, string? pattern = null, string? prefix = null, int seqDigits = 4)
        => FormatPattern(
            string.IsNullOrWhiteSpace(pattern) ? DefaultConfig.ErpOrderPattern : pattern,
            prefix ?? DefaultConfig.ErpOrderPrefix,
            DefaultConfig.ErpOrderPrefix,
            utcNow,
            seq: seq,
            seqDigits: seqDigits,
            randDigits: 4);

    public static async Task<OrderNumberConfig> ReadConfigAsync(
        DbContext db, Guid tenantId, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return DefaultConfig;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT customer_order_pattern, customer_order_prefix,
                       custom_order_pattern, custom_order_prefix,
                       kaarigar_order_pattern, kaarigar_order_prefix,
                       erp_order_pattern, erp_order_prefix,
                       erp_order_seq_digits, erp_order_start_seq, erp_order_reset_scope
                FROM platform.sku_configs
                WHERE tenant_id = @t
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct)) return DefaultConfig;
            return new OrderNumberConfig(
                CustomerOrderPattern: FallbackStr(ErpSql.S(r, 0), DefaultConfig.CustomerOrderPattern),
                CustomerOrderPrefix: FallbackStr(ErpSql.S(r, 1), DefaultConfig.CustomerOrderPrefix),
                CustomOrderPattern: FallbackStr(ErpSql.S(r, 2), DefaultConfig.CustomOrderPattern),
                CustomOrderPrefix: FallbackStr(ErpSql.S(r, 3), DefaultConfig.CustomOrderPrefix),
                KaarigarOrderPattern: FallbackStr(ErpSql.S(r, 4), DefaultConfig.KaarigarOrderPattern),
                KaarigarOrderPrefix: FallbackStr(ErpSql.S(r, 5), DefaultConfig.KaarigarOrderPrefix),
                ErpOrderPattern: FallbackStr(ErpSql.S(r, 6), DefaultConfig.ErpOrderPattern),
                ErpOrderPrefix: FallbackStr(ErpSql.S(r, 7), DefaultConfig.ErpOrderPrefix),
                ErpOrderSeqDigits: Math.Clamp(ErpSql.I(r, 8) <= 0 ? 4 : ErpSql.I(r, 8), 2, 10),
                ErpOrderStartSeq: Math.Max(1, ErpSql.I(r, 9)),
                ErpOrderResetScope: ErpSql.S(r, 10) is "monthly" or "global" ? ErpSql.S(r, 10) : "daily");
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    public static async Task<int> NextCounterAsync(
        DbContext db, Guid tenantId, string scopeKey, int startSeq, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return Math.Max(1, startSeq);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var normalizedStart = Math.Max(1, startSeq);
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO platform.sku_configs (tenant_id, erp_order_counters, updated_at)
                VALUES (@t, jsonb_build_object(@k, @st), now())
                ON CONFLICT (tenant_id) DO UPDATE SET
                    erp_order_counters = jsonb_set(
                        COALESCE(platform.sku_configs.erp_order_counters, '{}'::jsonb),
                        ARRAY[@k],
                        to_jsonb(GREATEST(COALESCE((platform.sku_configs.erp_order_counters ->> @k)::int, 0) + 1, @st))
                    ),
                    updated_at = now()
                RETURNING (erp_order_counters ->> @k)::int;
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "k", scopeKey);
            ErpSql.AddParam(cmd, "st", normalizedStart);
            var raw = await cmd.ExecuteScalarAsync(ct);
            return raw is null or DBNull ? normalizedStart : Convert.ToInt32(raw);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    public static async Task<string> NextErpOrderNumberAsync(
        DbContext db, Guid tenantId, DateTime utcNow, OrderNumberConfig? cfg = null, CancellationToken ct = default)
    {
        var active = cfg ?? await ReadConfigAsync(db, tenantId, ct);
        var periodKey = active.ErpOrderResetScope switch
        {
            "global" => "erp|__GLOBAL__",
            "monthly" => $"erp|{utcNow:yyyy-MM}",
            _ => $"erp|{utcNow:yyyy-MM-dd}",
        };
        var seq = await NextCounterAsync(db, tenantId, periodKey, active.ErpOrderStartSeq, ct);
        return GenerateErpOrderNumber(seq, utcNow, active.ErpOrderPattern, active.ErpOrderPrefix, active.ErpOrderSeqDigits);
    }

    public static async Task<string> NextCustomerOrderNumberAsync(
        DbContext db, Guid tenantId, DateTime utcNow, OrderNumberConfig? cfg = null, CancellationToken ct = default)
    {
        var active = cfg ?? await ReadConfigAsync(db, tenantId, ct);
        int? seq = active.CustomerOrderPattern.Contains("{SEQ}", StringComparison.Ordinal)
            ? await NextCounterAsync(db, tenantId, $"cust|{utcNow:yyyy-MM}", 1, ct)
            : null;
        return GenerateCustomerFacingOrderNumber(
            utcNow, active.CustomerOrderPattern, active.CustomerOrderPrefix, seq, active.ErpOrderSeqDigits);
    }

    public static async Task<string> NextCustomOrderNumberAsync(
        DbContext db, Guid tenantId, string? customerId, DateTime utcNow, OrderNumberConfig? cfg = null, CancellationToken ct = default)
    {
        var active = cfg ?? await ReadConfigAsync(db, tenantId, ct);
        int? seq = active.CustomOrderPattern.Contains("{SEQ}", StringComparison.Ordinal)
            ? await NextCounterAsync(db, tenantId, $"custom|{utcNow:yyyy-MM}", 1, ct)
            : null;
        return GenerateCustomOrderNumber(
            customerId, utcNow, active.CustomOrderPattern, active.CustomOrderPrefix, seq, active.ErpOrderSeqDigits);
    }

    public static async Task<string> NextWorkshopOrderNumberAsync(
        DbContext db, Guid tenantId, string? kaarigarId, string? customerId, DateTime utcNow, OrderNumberConfig? cfg = null, CancellationToken ct = default)
    {
        var active = cfg ?? await ReadConfigAsync(db, tenantId, ct);
        int? seq = active.KaarigarOrderPattern.Contains("{SEQ}", StringComparison.Ordinal)
            ? await NextCounterAsync(db, tenantId, $"wo|{utcNow:yyyy-MM}", 1, ct)
            : null;
        return GenerateWorkshopOrderNumber(
            kaarigarId, customerId, utcNow, active.KaarigarOrderPattern, active.KaarigarOrderPrefix, seq, active.ErpOrderSeqDigits);
    }

    private static string FallbackStr(string? candidate, string fallback)
        => string.IsNullOrWhiteSpace(candidate) ? fallback : candidate.Trim();
}

internal static class ErpSql
{
    public static void AddParam(DbCommand cmd, string name, object? value)
    {
        var p = cmd.CreateParameter();
        p.ParameterName = name;
        p.Value = value ?? DBNull.Value;
        cmd.Parameters.Add(p);
    }

    public static void AddParam(DbCommand cmd, string name, Guid? value)
    {
        var p = cmd.CreateParameter();
        p.ParameterName = name;
        p.DbType = DbType.Guid;
        p.Value = value.HasValue ? value.Value : DBNull.Value;
        cmd.Parameters.Add(p);
    }

    public static void AddParam(DbCommand cmd, string name, DateTime? value)
    {
        var p = cmd.CreateParameter();
        p.ParameterName = name;
        p.DbType = DbType.DateTime;
        if (value.HasValue)
        {
            var dt = value.Value.Kind == DateTimeKind.Utc
                ? value.Value
                : (value.Value.Kind == DateTimeKind.Local
                    ? value.Value.ToUniversalTime()
                    : DateTime.SpecifyKind(value.Value, DateTimeKind.Utc));
            p.Value = dt;
        }
        else
        {
            p.Value = DBNull.Value;
        }
        cmd.Parameters.Add(p);
    }

    public static string S(DbDataReader r, int i) => r.IsDBNull(i) ? "" : r.GetString(i);
    public static int I(DbDataReader r, int i) => r.IsDBNull(i) ? 0 : r.GetInt32(i);
    public static int? IN(DbDataReader r, int i) => r.IsDBNull(i) ? null : r.GetInt32(i);
    public static long L(DbDataReader r, int i) => r.IsDBNull(i) ? 0L : r.GetInt64(i);
    public static double D(DbDataReader r, int i) => r.IsDBNull(i) ? 0.0 : r.GetDouble(i);
    public static double? DN(DbDataReader r, int i) => r.IsDBNull(i) ? null : r.GetDouble(i);
    public static bool B(DbDataReader r, int i) => !r.IsDBNull(i) && r.GetBoolean(i);
    public static Guid G(DbDataReader r, int i) => r.IsDBNull(i) ? Guid.Empty : r.GetGuid(i);
    public static Guid? GN(DbDataReader r, int i) => r.IsDBNull(i) ? null : r.GetGuid(i);
    public static DateTime DT(DbDataReader r, int i) => r.IsDBNull(i) ? DateTime.UtcNow : r.GetDateTime(i);
    public static DateTime? DTN(DbDataReader r, int i) => r.IsDBNull(i) ? null : r.GetDateTime(i);

    public static string Slug(string value)
    {
        var chars = value.Trim().ToLowerInvariant().Select(c => char.IsLetterOrDigit(c) ? c : '-').ToArray();
        var slug = new string(chars);
        while (slug.Contains("--", StringComparison.Ordinal)) slug = slug.Replace("--", "-", StringComparison.Ordinal);
        return slug.Trim('-');
    }

    public static string CleanCode(string? raw)
        => OrderNumberGenerator.CleanCode(raw);

    public static string BuildCodeToken(string? raw, string fallback = "GEN")
        => OrderNumberGenerator.BuildCodeToken(raw, fallback);

    public static string GenerateCustomerFacingOrderNumber(DateTime utcNow)
        => OrderNumberGenerator.GenerateCustomerFacingOrderNumber(utcNow);

    public static string GenerateCustomOrderNumber(string? customerId, DateTime utcNow)
        => OrderNumberGenerator.GenerateCustomOrderNumber(customerId, utcNow);

    public static string GenerateWorkshopOrderNumber(string? kaarigarId, string? customerId, DateTime utcNow)
        => OrderNumberGenerator.GenerateWorkshopOrderNumber(kaarigarId, customerId, utcNow);

    public static async Task RequireSellerAccessAsync(
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        string? screen = null,
        string? action = null,
        CancellationToken ct = default)
    {
        if (!current.IsAuthenticated)
            throw DomainException.Unauthorized("Authentication required.");

        // Super Admin always has unrestricted access across every module & action.
        if (current.IsInRole(Roles.Admin))
            return;

        var isOwnerRole = current.IsInRole(Roles.SellerOwner);
        if (!isOwnerRole && !current.IsInRole(Roles.SellerStaff))
            throw DomainException.Forbidden("Owner or authorized staff access is required.");

        if (!db.Database.IsRelational() || string.IsNullOrWhiteSpace(screen))
            return;

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT is_active, permissions::text
                FROM identity.staff_permissions
                WHERE tenant_id = @t AND user_id = @u
                LIMIT 1
                """;
            AddParam(cmd, "t", tenant.TenantId);
            AddParam(cmd, "u", current.UserId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct))
            {
                // Primary seller_owner with no explicit staff restriction profile retains default owner access;
                // all other roles (seller_staff) require Super Admin permission assignment.
                if (isOwnerRole) return;
                throw DomainException.Forbidden("Staff permission profile not found. Ask Super Admin to grant access.");
            }

            if (!r.GetBoolean(0))
                throw DomainException.Forbidden("Staff account is currently disabled.");

            if (string.IsNullOrWhiteSpace(action)) return;
            var json = S(r, 1);
            if (string.IsNullOrWhiteSpace(json)) return;
            var map = JsonSerializer.Deserialize<Dictionary<string, Dictionary<string, bool>>>(json);
            if (map is null || !map.TryGetValue(screen, out var perms) ||
                !perms.TryGetValue(action, out var allowed) || !allowed)
            {
                throw DomainException.Forbidden($"Missing '{action}' permission for '{screen}'.");
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    /// <summary>
    /// Non-throwing counterpart to <see cref="RequireSellerAccessAsync"/>.
    /// Needed by reads that must serve *every* signed-in user — the owner CMS
    /// row, for instance. Those answer 403 today, which leaves a shopper with
    /// no coupons, no navigation layout and no hero slides: the storefront has
    /// nothing to render. Callers filter the payload instead of failing, so a
    /// shopper gets shop data and never the owner's books.
    /// </summary>
    public static async Task<bool> HasSellerAccessAsync(
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        string? screen = null,
        string? action = null,
        CancellationToken ct = default)
    {
        if (!current.IsAuthenticated) return false;
        if (current.IsInRole(Roles.SellerOwner, Roles.Admin)) return true;
        if (!current.IsInRole(Roles.SellerStaff)) return false;

        try
        {
            await RequireSellerAccessAsync(db, tenant, current, screen, action, ct);
            return true;
        }
        catch (DomainException)
        {
            // No staff profile, or the screen/action is not permitted — treat
            // as "not a seller" rather than aborting the whole read.
            return false;
        }
    }

    public static async Task<string> ResolveUserNameAsync(
        CatalogDbContext db, Guid? userId, CancellationToken ct)
    {
        if (userId is not { } id || id == Guid.Empty || !db.Database.IsRelational()) return "Owner";
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT name FROM identity.users WHERE id = @id LIMIT 1";
            AddParam(cmd, "id", id);
            return (await cmd.ExecuteScalarAsync(ct))?.ToString() ?? "Staff";
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    public static async Task<Guid?> ResolveCustomerUserIdAsync(
        DbConnection conn,
        Guid tenantId,
        Guid customerId,
        CancellationToken ct)
    {
        var ids = await ResolveCustomerUserIdsAsync(conn, tenantId, customerId, null, ct);
        return ids.Count > 0 ? ids[0] : null;
    }

    public static async Task<List<Guid>> ResolveCustomerUserIdsAsync(
        DbConnection conn,
        Guid tenantId,
        Guid customerId,
        string? phoneHint = null,
        CancellationToken ct = default)
    {
        var ids = new HashSet<Guid>();
        var phones = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        if (!string.IsNullOrWhiteSpace(phoneHint))
            phones.Add(phoneHint.Trim());

        if (customerId != Guid.Empty)
        {
            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    SELECT user_id, phone
                    FROM ordering.erp_customers
                    WHERE id = @cid AND tenant_id = @t
                    LIMIT 1
                    """;
                AddParam(cmd, "cid", customerId);
                AddParam(cmd, "t", tenantId);
                await using var r = await cmd.ExecuteReaderAsync(ct);
                if (await r.ReadAsync(ct))
                {
                    if (!r.IsDBNull(0))
                    {
                        var uid = G(r, 0);
                        if (uid != Guid.Empty) ids.Add(uid);
                    }
                    var ph = S(r, 1);
                    if (!string.IsNullOrWhiteSpace(ph)) phones.Add(ph);
                }
            }

            await using (var uDirect = conn.CreateCommand())
            {
                uDirect.CommandText = """
                    SELECT id, phone
                    FROM identity.users
                    WHERE id = @uid AND tenant_id = @t AND is_active = true
                    LIMIT 1
                    """;
                AddParam(uDirect, "uid", customerId);
                AddParam(uDirect, "t", tenantId);
                await using var ur = await uDirect.ExecuteReaderAsync(ct);
                if (await ur.ReadAsync(ct))
                {
                    var uid = G(ur, 0);
                    if (uid != Guid.Empty) ids.Add(uid);
                    var ph = S(ur, 1);
                    if (!string.IsNullOrWhiteSpace(ph)) phones.Add(ph);
                }
            }
        }

        var last10s = phones
            .Select(p => new string(p.Where(char.IsDigit).ToArray()))
            .Select(d => d.Length > 10 ? d[^10..] : d)
            .Where(d => d.Length >= 8)
            .Distinct(StringComparer.Ordinal)
            .ToArray();

        if (last10s.Length > 0)
        {
            await using var phoneCmd = conn.CreateCommand();
            phoneCmd.CommandText = """
                SELECT id
                FROM identity.users
                WHERE tenant_id = @t
                  AND is_active = true
                  AND RIGHT(regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g'), 10) = ANY(@phones)
                """;
            AddParam(phoneCmd, "t", tenantId);
            AddParam(phoneCmd, "phones", last10s);
            await using var pr = await phoneCmd.ExecuteReaderAsync(ct);
            while (await pr.ReadAsync(ct))
            {
                var uid = G(pr, 0);
                if (uid != Guid.Empty) ids.Add(uid);
            }
        }

        return ids.ToList();
    }

    public static async Task PublishToCustomerUsersAsync(
        IRealtimeEventPublisher realtime,
        DbConnection conn,
        Guid tenantId,
        Guid customerId,
        string eventType,
        object payload,
        string? phoneHint = null,
        CancellationToken ct = default)
    {
        var userIds = await ResolveCustomerUserIdsAsync(conn, tenantId, customerId, phoneHint, ct);
        foreach (var uid in userIds)
        {
            await realtime.PublishAsync(
                tenantId,
                eventType,
                payload,
                new RealtimeAudience(UserId: uid),
                CancellationToken.None);
        }
    }

    public static async Task PublishToCustomerUsersAsync(
        IRealtimeEventPublisher realtime,
        CatalogDbContext db,
        Guid tenantId,
        Guid customerId,
        string eventType,
        object payload,
        string? phoneHint = null,
        CancellationToken ct = default)
    {
        if (!db.Database.IsRelational()) return;
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await PublishToCustomerUsersAsync(realtime, conn, tenantId, customerId, eventType, payload, phoneHint, ct);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    public static async Task<Guid> EnsureIdentityUserAsync(
        DbConnection conn,
        Guid tenantId,
        string name,
        string phone,
        string? email,
        string roleName,
        CancellationToken ct,
        Guid? sellerId = null)
    {
        var normalizedPhone = NormalizeIdentityPhone(phone);
        var cleanDigits = new string(normalizedPhone.Where(char.IsDigit).ToArray());
        var cleanLast10 = cleanDigits.Length > 10 ? cleanDigits[^10..] : cleanDigits;
        var resolvedEmail = string.IsNullOrWhiteSpace(email)
            ? $"user.{cleanDigits}@aurellejewels.local"
            : email.Trim();
        var resolvedSellerId = string.Equals(roleName, Roles.Customer, StringComparison.OrdinalIgnoreCase)
            ? null
            : sellerId;

        await using (var find = conn.CreateCommand())
        {
            find.CommandText = """
                SELECT id FROM identity.users
                WHERE tenant_id = @t
                  AND (phone = @p OR (length(@l10) >= 8 AND RIGHT(regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g'), 10) = @l10))
                ORDER BY (phone = @p) DESC, created_at ASC
                LIMIT 1
                """;
            AddParam(find, "t", tenantId);
            AddParam(find, "p", normalizedPhone);
            AddParam(find, "l10", cleanLast10);
            var existing = await find.ExecuteScalarAsync(ct);
            if (existing is Guid gid && gid != Guid.Empty)
            {
                await using var upd = conn.CreateCommand();
                upd.CommandText = """
                    UPDATE identity.users
                    SET name = CASE WHEN @n <> '' THEN @n ELSE name END,
                        email = CASE WHEN @e <> '' THEN @e ELSE email END,
                        seller_id = COALESCE(seller_id, @sid),
                        updated_at = now()
                    WHERE id = @id
                    """;
                AddParam(upd, "n", name.Trim());
                AddParam(upd, "e", resolvedEmail);
                AddParam(upd, "sid", resolvedSellerId);
                AddParam(upd, "id", gid);
                await upd.ExecuteNonQueryAsync(ct);

                await using var grantRole = conn.CreateCommand();
                grantRole.CommandText = """
                    INSERT INTO identity.user_roles (user_id, role_id)
                    SELECT @u, r.id FROM identity.roles r WHERE lower(r.name) = lower(@role)
                    ON CONFLICT DO NOTHING;
                    """;
                AddParam(grantRole, "u", gid);
                AddParam(grantRole, "role", roleName);
                await grantRole.ExecuteNonQueryAsync(ct);
                return gid;
            }
        }

        var userId = Guid.CreateVersion7();
        await using (var ins = conn.CreateCommand())
        {
            ins.CommandText = """
                INSERT INTO identity.users (
                    id, tenant_id, seller_id, phone, email, name, is_active, created_at, updated_at
                ) VALUES (
                    @id, @t, @sid, @p, @e, @n, true, now(), now()
                )
                ON CONFLICT (tenant_id, phone) DO UPDATE SET
                    name = EXCLUDED.name,
                    seller_id = COALESCE(identity.users.seller_id, EXCLUDED.seller_id),
                    updated_at = now()
                RETURNING id;
                """;
            AddParam(ins, "id", userId);
            AddParam(ins, "t", tenantId);
            AddParam(ins, "sid", resolvedSellerId);
            AddParam(ins, "p", normalizedPhone);
            AddParam(ins, "e", resolvedEmail);
            AddParam(ins, "n", name.Trim());
            var scalar = await ins.ExecuteScalarAsync(ct);
            if (scalar is Guid actualId && actualId != Guid.Empty) userId = actualId;
        }

        await using (var roleCmd = conn.CreateCommand())
        {
            roleCmd.CommandText = """
                INSERT INTO identity.user_roles (user_id, role_id)
                SELECT @u, r.id FROM identity.roles r WHERE lower(r.name) = lower(@role)
                ON CONFLICT DO NOTHING;
                """;
            AddParam(roleCmd, "u", userId);
            AddParam(roleCmd, "role", roleName);
            await roleCmd.ExecuteNonQueryAsync(ct);
        }

        return userId;
    }

    public static async Task<string?> ResolveUserPhoneAsync(
        CatalogDbContext db, Guid userId, CancellationToken ct)
    {
        if (userId == Guid.Empty || !db.Database.IsRelational()) return null;
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT phone FROM identity.users WHERE id = @id LIMIT 1";
            AddParam(cmd, "id", userId);
            var result = await cmd.ExecuteScalarAsync(ct);
            return result?.ToString();
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static string NormalizeIdentityPhone(string phone)
    {
        var normalized = phone.Trim()
            .Replace(" ", "")
            .Replace("-", "")
            .Replace("(", "")
            .Replace(")", "");
        if (normalized.Length == 10 && normalized.All(char.IsDigit))
            return $"+91{normalized}";
        if (!normalized.StartsWith('+') && normalized.All(char.IsDigit))
            return $"+{normalized}";
        return normalized;
    }
}
