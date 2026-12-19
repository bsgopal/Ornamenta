using System.Data;
using System.Data.Common;
using System.Text.Json;
using BuildingBlocks.Caching;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

public sealed record CompanySettingsDto(
    string CompanyName,
    string Tagline,
    string LogoUrl,
    string Address,
    string City,
    string State,
    string Pincode,
    string Gstin,
    string PanNo,
    string BisRegNo,
    string Phone,
    string Email,
    string Website,
    string BankName,
    string AccountNo,
    string Ifsc,
    string UpiId,
    string SignatoryLabel,
    string TermsAndConditions,
    JsonElement? CardDisplayConfig = null);

public sealed record SkuBatchConfigDto(
    string SkuFormatMode,
    string SeqMode,
    string Pattern,
    string Delimiter,
    int SeqDigits,
    int StartSeq,
    string Scope,
    string BatchFormatMode,
    string BatchSeqMode,
    string BatchPattern,
    string BatchPrefix,
    string BatchDelimiter,
    int BatchSeqDigits,
    int BatchStartSeq,
    string BatchResetScope,
    string CustomerOrderPattern = "{PREFIX}-{YYYY}-{RAND}",
    string CustomerOrderPrefix = "ORD",
    string CustomOrderPattern = "{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}",
    string CustomOrderPrefix = "CORD",
    string KaarigarOrderPattern = "{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}",
    string KaarigarOrderPrefix = "WO",
    string ErpOrderPattern = "{PREFIX}-{YY}{MM}{DD}-{SEQ}",
    string ErpOrderPrefix = "ERP",
    int ErpOrderSeqDigits = 4,
    int ErpOrderStartSeq = 1,
    string ErpOrderResetScope = "daily");

public sealed record NextSkuRequest(
    string? MetalCode,
    string? ItemCode,
    string? DesignCode,
    string? BrandCode,
    string? PurityCode,
    string? FloorCode);

public sealed record CreateBatchRequest(
    string? BatchLabel,
    string? SourceMode,
    string? FloorName);

public sealed record StockBatchDto(
    Guid Id,
    string BatchNumber,
    string BatchLabel,
    string SourceMode,
    string Status,
    string FloorName,
    string CreatedByName,
    DateTime StartedAt,
    DateTime? ClosedAt,
    int ItemCount,
    double TotalGrossGrams,
    double TotalNetGrams);

public sealed record InvoiceTemplateDto(
    string DocType,
    string Title,
    string AccentTheme,
    string PaperFormat,
    bool ShowLogo,
    bool ShowGstin,
    bool ShowTerms,
    bool ShowTare,
    bool ShowStoneRate,
    bool ShowWaMc,
    bool ShowHuid,
    bool ShowDues);

public sealed record StaffPermissionRecordDto(
    Guid UserId,
    string UserName,
    string Phone,
    string Email,
    string RoleLabel,
    string BranchFloor,
    bool IsActive,
    Dictionary<string, Dictionary<string, bool>> Permissions);

/// <summary>
/// Company Management (Branding/GSTIN/Terms, Staff CRUD Permissions,
/// Customizable Numeric/Alphanumeric SKU & Batch ID Generators, and Invoice Templates).
/// </summary>
public static class CompanySettingsEndpoints
{
    public static IEndpointRouteBuilder MapCompanySettingsEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var pub = endpoints.MapGroup("/api/v1/company");
        pub.MapGet("/settings", GetCompanySettingsAsync);

        var owner = endpoints.MapGroup("/api/v1/owner").RequireAuthorization();

        owner.MapGet("/company/settings", GetCompanySettingsAsync);
        owner.MapPut("/company/settings", SaveCompanySettingsAsync);
        owner.MapPatch("/company/card-display", SaveCardDisplayConfigAsync);

        owner.MapGet("/settings/sku-batch", GetSkuBatchConfigAsync);
        owner.MapPut("/settings/sku-batch", SaveSkuBatchConfigAsync);
        owner.MapPost("/sku/next", GenerateNextSkuAsync);

        owner.MapGet("/batches", ListBatchesAsync);
        owner.MapPost("/batches", CreateBatchAsync);
        owner.MapPatch("/batches/{id:guid}/close", CloseBatchAsync);
        owner.MapPatch("/batches/{id:guid}/reopen", ReopenBatchAsync);

        owner.MapGet("/invoice-templates", ListInvoiceTemplatesAsync);
        owner.MapPut("/invoice-templates", SaveInvoiceTemplateAsync);

        owner.MapGet("/staff/permissions", ListStaffPermissionsAsync);
        owner.MapPut("/staff/permissions", UpsertStaffPermissionAsync);

        return endpoints;
    }

    private static async Task<IResult> GetCompanySettingsAsync(
        CatalogDbContext db, ITenantContext tenant, ITaggedCache cache, CancellationToken ct)
    {
        if (!db.Database.IsRelational())
            return Results.Ok(EmptyCompany());

        var dto = await cache.GetOrCreateAsync(
            $"company:settings:{tenant.TenantId}",
            TimeSpan.FromSeconds(60),
            [CatalogCacheTags.CompanyForTenant(tenant.TenantId)],
            async innerCt =>
            {
                await ErpSchemaBootstrap.EnsureAsync(db, innerCt);
                var conn = db.Database.GetDbConnection();
                var close = conn.State != ConnectionState.Open;
                if (close) await conn.OpenAsync(innerCt);
                try
                {
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = """
                        SELECT company_name, tagline, logo_url, address, city, state, pincode,
                               gstin, pan_no, bis_reg_no, phone, email, website,
                               bank_name, account_no, ifsc, upi_id, signatory_label, terms_and_conditions,
                               COALESCE(card_display_config::text, '{}')
                        FROM platform.store_settings WHERE tenant_id = @t
                        """;
                    AddParam(cmd, "t", tenant.TenantId);
                    await using var r = await cmd.ExecuteReaderAsync(innerCt);
                    if (!await r.ReadAsync(innerCt))
                        return EmptyCompany();

                    JsonElement? cardCfg = null;
                    var cardRaw = S(r, 19);
                    if (!string.IsNullOrWhiteSpace(cardRaw) && cardRaw.Trim() != "{}")
                    {
                        using var doc = JsonDocument.Parse(cardRaw);
                        cardCfg = doc.RootElement.Clone();
                    }

                    return new CompanySettingsDto(
                        S(r, 0), S(r, 1), S(r, 2), S(r, 3), S(r, 4), S(r, 5), S(r, 6),
                        S(r, 7), S(r, 8), S(r, 9), S(r, 10), S(r, 11), S(r, 12),
                        S(r, 13), S(r, 14), S(r, 15), S(r, 16), S(r, 17), S(r, 18), cardCfg);
                }
                finally
                {
                    if (close) await conn.CloseAsync();
                }
            },
            ct);
        return Results.Ok(dto ?? EmptyCompany());
    }

    private static async Task<IResult> SaveCompanySettingsAsync(
        CompanySettingsDto req, CatalogDbContext db, ITenantContext tenant,
        ICurrentUser current, IRealtimeEventPublisher realtime, ITaggedCache cache, CancellationToken ct)
    {
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO platform.store_settings (
                    tenant_id, company_name, tagline, logo_url, address, city, state, pincode,
                    gstin, pan_no, bis_reg_no, phone, email, website,
                    bank_name, account_no, ifsc, upi_id, signatory_label, terms_and_conditions,
                    card_display_config, updated_at
                ) VALUES (
                    @t, @cn, @tg, @lu, @ad, @ct, @st, @pin,
                    @gst, @pan, @bis, @ph, @em, @web,
                    @bk, @ac, @ifsc, @upi, @sig, @terms,
                    COALESCE(NULLIF(CAST(@card AS jsonb), '{}'::jsonb), '{}'::jsonb), now()
                )
                ON CONFLICT (tenant_id) DO UPDATE SET
                    company_name = EXCLUDED.company_name,
                    tagline = EXCLUDED.tagline,
                    logo_url = EXCLUDED.logo_url,
                    address = EXCLUDED.address,
                    city = EXCLUDED.city,
                    state = EXCLUDED.state,
                    pincode = EXCLUDED.pincode,
                    gstin = EXCLUDED.gstin,
                    pan_no = EXCLUDED.pan_no,
                    bis_reg_no = EXCLUDED.bis_reg_no,
                    phone = EXCLUDED.phone,
                    email = EXCLUDED.email,
                    website = EXCLUDED.website,
                    bank_name = EXCLUDED.bank_name,
                    account_no = EXCLUDED.account_no,
                    ifsc = EXCLUDED.ifsc,
                    upi_id = EXCLUDED.upi_id,
                    signatory_label = EXCLUDED.signatory_label,
                    terms_and_conditions = EXCLUDED.terms_and_conditions,
                    card_display_config = CASE
                        WHEN @hasCard THEN CAST(@card AS jsonb)
                        ELSE platform.store_settings.card_display_config
                    END,
                    updated_at = now();
                """;
            var hasCard = req.CardDisplayConfig is { ValueKind: JsonValueKind.Object };
            var cardJson = hasCard ? req.CardDisplayConfig!.Value.GetRawText() : "{}";
            AddParam(cmd, "t", tenant.TenantId);
            AddParam(cmd, "cn", req.CompanyName ?? "");
            AddParam(cmd, "tg", req.Tagline ?? "");
            AddParam(cmd, "lu", req.LogoUrl ?? "");
            AddParam(cmd, "ad", req.Address ?? "");
            AddParam(cmd, "ct", req.City ?? "");
            AddParam(cmd, "st", req.State ?? "");
            AddParam(cmd, "pin", req.Pincode ?? "");
            AddParam(cmd, "gst", req.Gstin ?? "");
            AddParam(cmd, "pan", req.PanNo ?? "");
            AddParam(cmd, "bis", req.BisRegNo ?? "");
            AddParam(cmd, "ph", req.Phone ?? "");
            AddParam(cmd, "em", req.Email ?? "");
            AddParam(cmd, "web", req.Website ?? "");
            AddParam(cmd, "bk", req.BankName ?? "");
            AddParam(cmd, "ac", req.AccountNo ?? "");
            AddParam(cmd, "ifsc", req.Ifsc ?? "");
            AddParam(cmd, "upi", req.UpiId ?? "");
            AddParam(cmd, "sig", req.SignatoryLabel ?? "");
            AddParam(cmd, "terms", req.TermsAndConditions ?? "");
            AddParam(cmd, "hasCard", hasCard);
            AddParam(cmd, "card", cardJson);
            await cmd.ExecuteNonQueryAsync(ct);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.CompanySettingsUpdated,
                new { settings = req });
            await cache.InvalidateTagsAsync(CatalogCacheTags.CompanyForTenant(tenant.TenantId));
            return Results.Ok(req);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> SaveCardDisplayConfigAsync(
        JsonElement cardDisplayConfig, CatalogDbContext db, ITenantContext tenant,
        ICurrentUser current, IRealtimeEventPublisher realtime, ITaggedCache cache, CancellationToken ct)
    {
        if (cardDisplayConfig.ValueKind != JsonValueKind.Object)
            throw DomainException.Validation("cardDisplayConfig", "Card display settings must be an object.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO platform.store_settings (tenant_id, card_display_config, updated_at)
                VALUES (@t, CAST(@card AS jsonb), now())
                ON CONFLICT (tenant_id) DO UPDATE SET
                    card_display_config = CAST(@card AS jsonb),
                    updated_at = now();
                """;
            AddParam(cmd, "t", tenant.TenantId);
            AddParam(cmd, "card", cardDisplayConfig.GetRawText());
            await cmd.ExecuteNonQueryAsync(ct);

            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.CompanySettingsUpdated,
                new { cardDisplayConfig });
            await cache.InvalidateTagsAsync(CatalogCacheTags.CompanyForTenant(tenant.TenantId));
            return Results.Ok(cardDisplayConfig);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> GetSkuBatchConfigAsync(
        CatalogDbContext db, ITenantContext tenant, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return Results.Ok(DefaultSkuBatchConfig());
        var cfg = await ReadSkuBatchInternalAsync(db, tenant.TenantId, ct);
        return Results.Ok(cfg);
    }

    private static async Task<IResult> SaveSkuBatchConfigAsync(
        SkuBatchConfigDto req, CatalogDbContext db, ITenantContext tenant,
        ICurrentUser current, IRealtimeEventPublisher realtime, CancellationToken ct)
    {
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO platform.sku_configs (
                    tenant_id, sku_format_mode, seq_mode, pattern, delimiter, seq_digits, start_seq, scope,
                    batch_format_mode, batch_seq_mode, batch_pattern, batch_prefix, batch_delimiter,
                    batch_seq_digits, batch_start_seq, batch_reset_scope,
                    customer_order_pattern, customer_order_prefix,
                    custom_order_pattern, custom_order_prefix,
                    kaarigar_order_pattern, kaarigar_order_prefix,
                    erp_order_pattern, erp_order_prefix, erp_order_seq_digits, erp_order_start_seq, erp_order_reset_scope,
                    updated_at
                ) VALUES (
                    @t, @sfm, @sm, @pat, @del, @sd, @ss, @sc,
                    @bfm, @bsm, @bp, @bpr, @bd, @bsd, @bss, @brs,
                    @cop, @copr, @cdop, @cdopr, @wop, @wopr, @eop, @eopr, @eosd, @eoss, @eors,
                    now()
                )
                ON CONFLICT (tenant_id) DO UPDATE SET
                    sku_format_mode = EXCLUDED.sku_format_mode,
                    seq_mode = EXCLUDED.seq_mode,
                    pattern = EXCLUDED.pattern,
                    delimiter = EXCLUDED.delimiter,
                    seq_digits = EXCLUDED.seq_digits,
                    start_seq = EXCLUDED.start_seq,
                    scope = EXCLUDED.scope,
                    batch_format_mode = EXCLUDED.batch_format_mode,
                    batch_seq_mode = EXCLUDED.batch_seq_mode,
                    batch_pattern = EXCLUDED.batch_pattern,
                    batch_prefix = EXCLUDED.batch_prefix,
                    batch_delimiter = EXCLUDED.batch_delimiter,
                    batch_seq_digits = EXCLUDED.batch_seq_digits,
                    batch_start_seq = EXCLUDED.batch_start_seq,
                    batch_reset_scope = EXCLUDED.batch_reset_scope,
                    customer_order_pattern = EXCLUDED.customer_order_pattern,
                    customer_order_prefix = EXCLUDED.customer_order_prefix,
                    custom_order_pattern = EXCLUDED.custom_order_pattern,
                    custom_order_prefix = EXCLUDED.custom_order_prefix,
                    kaarigar_order_pattern = EXCLUDED.kaarigar_order_pattern,
                    kaarigar_order_prefix = EXCLUDED.kaarigar_order_prefix,
                    erp_order_pattern = EXCLUDED.erp_order_pattern,
                    erp_order_prefix = EXCLUDED.erp_order_prefix,
                    erp_order_seq_digits = EXCLUDED.erp_order_seq_digits,
                    erp_order_start_seq = EXCLUDED.erp_order_start_seq,
                    erp_order_reset_scope = EXCLUDED.erp_order_reset_scope,
                    updated_at = now();
                """;
            AddParam(cmd, "t", tenant.TenantId);
            AddParam(cmd, "sfm", req.SkuFormatMode == "numeric" ? "numeric" : "alphanumeric");
            AddParam(cmd, "sm", req.SeqMode == "alphanumeric_base36" ? "alphanumeric_base36" : "numeric");
            AddParam(cmd, "pat", string.IsNullOrWhiteSpace(req.Pattern) ? "{METAL}-{ITEM}-{SEQ}" : req.Pattern.Trim());
            AddParam(cmd, "del", req.Delimiter ?? "-");
            AddParam(cmd, "sd", Math.Clamp(req.SeqDigits, 2, 10));
            AddParam(cmd, "ss", Math.Max(1, req.StartSeq));
            AddParam(cmd, "sc", req.Scope is "per_prefix" or "global" ? req.Scope : "per_metal_item");
            AddParam(cmd, "bfm", req.BatchFormatMode == "numeric" ? "numeric" : "alphanumeric");
            AddParam(cmd, "bsm", req.BatchSeqMode == "alphanumeric_base36" ? "alphanumeric_base36" : "numeric");
            AddParam(cmd, "bp", string.IsNullOrWhiteSpace(req.BatchPattern) ? "{PREFIX}-{YY}{MM}{DD}-{SEQ}" : req.BatchPattern.Trim());
            AddParam(cmd, "bpr", string.IsNullOrWhiteSpace(req.BatchPrefix) ? "BAT" : req.BatchPrefix.Trim());
            AddParam(cmd, "bd", req.BatchDelimiter ?? "-");
            AddParam(cmd, "bsd", Math.Clamp(req.BatchSeqDigits, 2, 10));
            AddParam(cmd, "bss", Math.Max(1, req.BatchStartSeq));
            AddParam(cmd, "brs", req.BatchResetScope is "monthly" or "global" ? req.BatchResetScope : "daily");
            AddParam(cmd, "cop", string.IsNullOrWhiteSpace(req.CustomerOrderPattern) ? "{PREFIX}-{YYYY}-{RAND}" : req.CustomerOrderPattern.Trim());
            AddParam(cmd, "copr", string.IsNullOrWhiteSpace(req.CustomerOrderPrefix) ? "ORD" : OrderNumberGenerator.CleanCode(req.CustomerOrderPrefix));
            AddParam(cmd, "cdop", string.IsNullOrWhiteSpace(req.CustomOrderPattern) ? "{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}" : req.CustomOrderPattern.Trim());
            AddParam(cmd, "cdopr", string.IsNullOrWhiteSpace(req.CustomOrderPrefix) ? "CORD" : OrderNumberGenerator.CleanCode(req.CustomOrderPrefix));
            AddParam(cmd, "wop", string.IsNullOrWhiteSpace(req.KaarigarOrderPattern) ? "{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}" : req.KaarigarOrderPattern.Trim());
            AddParam(cmd, "wopr", string.IsNullOrWhiteSpace(req.KaarigarOrderPrefix) ? "WO" : OrderNumberGenerator.CleanCode(req.KaarigarOrderPrefix));
            AddParam(cmd, "eop", string.IsNullOrWhiteSpace(req.ErpOrderPattern) ? "{PREFIX}-{YY}{MM}{DD}-{SEQ}" : req.ErpOrderPattern.Trim());
            AddParam(cmd, "eopr", string.IsNullOrWhiteSpace(req.ErpOrderPrefix) ? "ERP" : OrderNumberGenerator.CleanCode(req.ErpOrderPrefix));
            AddParam(cmd, "eosd", Math.Clamp(req.ErpOrderSeqDigits, 2, 10));
            AddParam(cmd, "eoss", Math.Max(1, req.ErpOrderStartSeq));
            AddParam(cmd, "eors", req.ErpOrderResetScope is "monthly" or "global" ? req.ErpOrderResetScope : "daily");
            await cmd.ExecuteNonQueryAsync(ct);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.SkuBatchConfigUpdated,
                new { config = req });
            return Results.Ok(req);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> GenerateNextSkuAsync(
        NextSkuRequest req, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
        IRealtimeEventPublisher realtime, TimeProvider clock, CancellationToken ct)
    {
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var cfg = await ReadSkuBatchInternalAsync(db, tenant.TenantId, ct);
        var now = clock.GetUtcNow().UtcDateTime;

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            Dictionary<string, int> counters = await ReadCounterMapAsync(conn, tenant.TenantId, "seq_counters", ct);
            var scopeKey = cfg.Scope == "global"
                ? "__GLOBAL__"
                : (cfg.Scope == "per_prefix"
                    ? $"{CleanCode(req.MetalCode)}|{CleanCode(req.ItemCode)}|{CleanCode(req.DesignCode)}|{CleanCode(req.BrandCode)}"
                    : $"{CleanCode(req.MetalCode)}|{CleanCode(req.ItemCode)}");

            var nextVal = counters.TryGetValue(scopeKey, out var cur) ? Math.Max(cur + 1, cfg.StartSeq) : cfg.StartSeq;
            string sku;
            while (true)
            {
                sku = FormatSku(cfg, req, nextVal, now);
                var exists = await db.Products.AnyAsync(p => p.DeletedAt == null && p.Sku == sku, ct);
                if (!exists) break;
                nextVal++;
            }

            counters[scopeKey] = nextVal;
            await WriteCounterMapAsync(conn, tenant.TenantId, "seq_counters", counters, ct);
            var result = new { sku, sequence = nextVal, formatMode = cfg.SkuFormatMode };
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.SkuGenerated, result);
            return Results.Ok(result);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> ListBatchesAsync(
        CatalogDbContext db, ITenantContext tenant, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return Results.Ok(Array.Empty<StockBatchDto>());
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT b.id, b.batch_number, b.batch_label, b.source_mode, b.status, b.floor_name,
                       b.created_by_name, b.started_at, b.closed_at,
                       COALESCE((SELECT count(*) FROM catalog.products p WHERE p.batch_id = b.id AND p.deleted_at IS NULL), 0),
                       COALESCE((SELECT sum(COALESCE(p.gross_weight_mg, 0)) / 1000.0 FROM catalog.products p WHERE p.batch_id = b.id AND p.deleted_at IS NULL), 0),
                       COALESCE((SELECT sum(COALESCE(p.net_weight_mg, 0)) / 1000.0 FROM catalog.products p WHERE p.batch_id = b.id AND p.deleted_at IS NULL), 0)
                FROM catalog.stock_entry_batches b
                WHERE b.tenant_id = @t
                ORDER BY b.started_at DESC
                """;
            AddParam(cmd, "t", tenant.TenantId);
            var list = new List<StockBatchDto>();
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new StockBatchDto(
                    r.GetGuid(0), r.GetString(1), S(r, 2), S(r, 3), S(r, 4), S(r, 5),
                    S(r, 6), r.GetDateTime(7), r.IsDBNull(8) ? null : r.GetDateTime(8),
                    Convert.ToInt32(r.GetValue(9)), Convert.ToDouble(r.GetValue(10)), Convert.ToDouble(r.GetValue(11))));
            }
            return Results.Ok(list);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CreateBatchAsync(
        CreateBatchRequest req, CatalogDbContext db, ITenantContext tenant,
        ICurrentUser current, IRealtimeEventPublisher realtime, TimeProvider clock, CancellationToken ct)
    {
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var cfg = await ReadSkuBatchInternalAsync(db, tenant.TenantId, ct);
        var now = clock.GetUtcNow().UtcDateTime;

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var counters = await ReadCounterMapAsync(conn, tenant.TenantId, "batch_counters", ct);
            var scopeKey = cfg.BatchResetScope switch
            {
                "daily" => now.ToString("yyyyMMdd"),
                "monthly" => now.ToString("yyyyMM"),
                _ => "__GLOBAL__"
            };

            var nextSeq = counters.TryGetValue(scopeKey, out var cur) ? Math.Max(cur + 1, cfg.BatchStartSeq) : cfg.BatchStartSeq;
            var actorName = await ResolveUserNameAsync(conn, current.UserId, ct);
            var batchNum = FormatBatchNumber(cfg, nextSeq, actorName, req.FloorName ?? "", now);
            counters[scopeKey] = nextSeq;
            await WriteCounterMapAsync(conn, tenant.TenantId, "batch_counters", counters, ct);

            var batchId = Guid.CreateVersion7();
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO catalog.stock_entry_batches (
                    id, tenant_id, batch_number, batch_label, source_mode, status,
                    floor_name, created_by_user_id, created_by_name, started_at
                ) VALUES (
                    @id, @t, @num, @lbl, @src, 'open', @flr, @uid, @unm, @now
                )
                """;
            AddParam(cmd, "id", batchId);
            AddParam(cmd, "t", tenant.TenantId);
            AddParam(cmd, "num", batchNum);
            AddParam(cmd, "lbl", (req.BatchLabel ?? "").Trim());
            AddParam(cmd, "src", string.IsNullOrWhiteSpace(req.SourceMode) ? "manual" : req.SourceMode.Trim());
            AddParam(cmd, "flr", (req.FloorName ?? "").Trim());
            AddParam(cmd, "uid", current.UserId);
            AddParam(cmd, "unm", actorName);
            AddParam(cmd, "now", now);
            await cmd.ExecuteNonQueryAsync(ct);

            var batch = new StockBatchDto(
                batchId, batchNum, (req.BatchLabel ?? "").Trim(),
                string.IsNullOrWhiteSpace(req.SourceMode) ? "manual" : req.SourceMode.Trim(),
                "open", (req.FloorName ?? "").Trim(), actorName, now, null, 0, 0, 0);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.StockBatchCreated, new { batch });
            return Results.Ok(batch);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CloseBatchAsync(
        Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
        IRealtimeEventPublisher realtime, TimeProvider clock, CancellationToken ct)
    {
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                UPDATE catalog.stock_entry_batches
                SET status = 'closed', closed_at = @now
                WHERE id = @id AND tenant_id = @t
                """;
            AddParam(cmd, "now", clock.GetUtcNow().UtcDateTime);
            AddParam(cmd, "id", id);
            AddParam(cmd, "t", tenant.TenantId);
            var n = await cmd.ExecuteNonQueryAsync(ct);
            if (n == 0) return Results.NotFound();
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.StockBatchClosed,
                new { id, status = "closed" });
            return Results.Ok(new { status = "closed" });
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> ReopenBatchAsync(
        Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
        IRealtimeEventPublisher realtime, CancellationToken ct)
    {
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                UPDATE catalog.stock_entry_batches
                SET status = 'open', closed_at = NULL
                WHERE id = @id AND tenant_id = @t
                """;
            AddParam(cmd, "id", id);
            AddParam(cmd, "t", tenant.TenantId);
            var n = await cmd.ExecuteNonQueryAsync(ct);
            if (n == 0) return Results.NotFound();

            await using var readCmd = conn.CreateCommand();
            readCmd.CommandText = """
                SELECT b.id, b.batch_number, b.batch_label, b.source_mode, b.status, b.floor_name,
                       b.created_by_name, b.started_at, b.closed_at,
                       COALESCE((SELECT count(*) FROM catalog.products p WHERE p.batch_id = b.id AND p.deleted_at IS NULL), 0),
                       COALESCE((SELECT sum(COALESCE(p.gross_weight_mg, 0)) / 1000.0 FROM catalog.products p WHERE p.batch_id = b.id AND p.deleted_at IS NULL), 0),
                       COALESCE((SELECT sum(COALESCE(p.net_weight_mg, 0)) / 1000.0 FROM catalog.products p WHERE p.batch_id = b.id AND p.deleted_at IS NULL), 0)
                FROM catalog.stock_entry_batches b
                WHERE b.id = @id AND b.tenant_id = @t
                """;
            AddParam(readCmd, "id", id);
            AddParam(readCmd, "t", tenant.TenantId);
            await using var r = await readCmd.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct)) return Results.NotFound();
            var dto = new StockBatchDto(
                r.GetGuid(0), r.GetString(1), S(r, 2), S(r, 3), S(r, 4), S(r, 5),
                S(r, 6), r.GetDateTime(7), r.IsDBNull(8) ? null : r.GetDateTime(8),
                Convert.ToInt32(r.GetValue(9)), Convert.ToDouble(r.GetValue(10)), Convert.ToDouble(r.GetValue(11)));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.StockBatchCreated,
                new { batch = dto });
            return Results.Ok(dto);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> ListInvoiceTemplatesAsync(
        CatalogDbContext db, ITenantContext tenant, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return Results.Ok(Array.Empty<InvoiceTemplateDto>());
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT doc_type, title, accent_theme, paper_format, show_logo, show_gstin,
                       show_terms, show_tare, show_stone_rate, show_wa_mc, show_huid, show_dues
                FROM platform.invoice_templates WHERE tenant_id = @t ORDER BY doc_type
                """;
            AddParam(cmd, "t", tenant.TenantId);
            var list = new List<InvoiceTemplateDto>();
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new InvoiceTemplateDto(
                    S(r, 0), S(r, 1), S(r, 2), S(r, 3),
                    r.GetBoolean(4), r.GetBoolean(5), r.GetBoolean(6), r.GetBoolean(7),
                    r.GetBoolean(8), r.GetBoolean(9), r.GetBoolean(10), r.GetBoolean(11)));
            }
            return Results.Ok(list);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> SaveInvoiceTemplateAsync(
        InvoiceTemplateDto req, CatalogDbContext db, ITenantContext tenant,
        ICurrentUser current, IRealtimeEventPublisher realtime, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(req.DocType))
            throw DomainException.Validation("docType", "Document type is required.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var id = $"{tenant.TenantId}:{req.DocType.Trim().ToLowerInvariant()}";
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO platform.invoice_templates (
                    id, tenant_id, doc_type, title, accent_theme, paper_format,
                    show_logo, show_gstin, show_terms, show_tare, show_stone_rate,
                    show_wa_mc, show_huid, show_dues, updated_at
                ) VALUES (
                    @id, @t, @dt, @ttl, @acc, @pf,
                    @sl, @sg, @st, @str, @ssr, @swm, @sh, @sd, now()
                )
                ON CONFLICT (id) DO UPDATE SET
                    title = EXCLUDED.title, accent_theme = EXCLUDED.accent_theme, paper_format = EXCLUDED.paper_format,
                    show_logo = EXCLUDED.show_logo, show_gstin = EXCLUDED.show_gstin, show_terms = EXCLUDED.show_terms,
                    show_tare = EXCLUDED.show_tare, show_stone_rate = EXCLUDED.show_stone_rate,
                    show_wa_mc = EXCLUDED.show_wa_mc, show_huid = EXCLUDED.show_huid, show_dues = EXCLUDED.show_dues,
                    updated_at = now();
                """;
            AddParam(cmd, "id", id);
            AddParam(cmd, "t", tenant.TenantId);
            AddParam(cmd, "dt", req.DocType.Trim().ToLowerInvariant());
            AddParam(cmd, "ttl", req.Title ?? "");
            AddParam(cmd, "acc", req.AccentTheme ?? "gold");
            AddParam(cmd, "pf", req.PaperFormat ?? "a4");
            AddParam(cmd, "sl", req.ShowLogo);
            AddParam(cmd, "sg", req.ShowGstin);
            AddParam(cmd, "st", req.ShowTerms);
            AddParam(cmd, "str", req.ShowTare);
            AddParam(cmd, "ssr", req.ShowStoneRate);
            AddParam(cmd, "swm", req.ShowWaMc);
            AddParam(cmd, "sh", req.ShowHuid);
            AddParam(cmd, "sd", req.ShowDues);
            await cmd.ExecuteNonQueryAsync(ct);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.InvoiceTemplateUpdated,
                new { template = req });
            return Results.Ok(req);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> ListStaffPermissionsAsync(
        CatalogDbContext db, ITenantContext tenant, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return Results.Ok(Array.Empty<StaffPermissionRecordDto>());
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT user_id, user_name, phone, email, role_label, branch_floor, is_active, permissions::text
                FROM identity.staff_permissions WHERE tenant_id = @t ORDER BY user_name
                """;
            AddParam(cmd, "t", tenant.TenantId);
            var list = new List<StaffPermissionRecordDto>();
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                var perms = JsonSerializer.Deserialize<Dictionary<string, Dictionary<string, bool>>>(S(r, 7))
                            ?? new();
                list.Add(new StaffPermissionRecordDto(
                    r.GetGuid(0), S(r, 1), S(r, 2), S(r, 3), S(r, 4), S(r, 5), r.GetBoolean(6), perms));
            }
            return Results.Ok(list);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> UpsertStaffPermissionAsync(
        StaffPermissionRecordDto req, CatalogDbContext db, ITenantContext tenant,
        ICurrentUser current, IRealtimeEventPublisher realtime, CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "staff", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var userId = req.UserId == Guid.Empty ? Guid.CreateVersion7() : req.UserId;
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            if (!string.IsNullOrWhiteSpace(req.Phone))
            {
                userId = await ErpSql.EnsureIdentityUserAsync(
                    conn, tenant.TenantId, req.UserName ?? "Staff", req.Phone, req.Email, Roles.SellerStaff, ct, current.SellerId);
            }
            var permsJson = JsonSerializer.Serialize(req.Permissions ?? new());
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO identity.staff_permissions (
                    user_id, tenant_id, user_name, phone, email, role_label, branch_floor, is_active, permissions, updated_at
                ) VALUES (
                    @uid, @t, @un, @ph, @em, @rl, @bf, @act, CAST(@perm AS jsonb), now()
                )
                ON CONFLICT (user_id) DO UPDATE SET
                    user_name = EXCLUDED.user_name,
                    phone = EXCLUDED.phone,
                    email = EXCLUDED.email,
                    role_label = EXCLUDED.role_label,
                    branch_floor = EXCLUDED.branch_floor,
                    is_active = EXCLUDED.is_active,
                    permissions = EXCLUDED.permissions,
                    updated_at = now();
                """;
            AddParam(cmd, "uid", userId);
            AddParam(cmd, "t", tenant.TenantId);
            AddParam(cmd, "un", req.UserName ?? "");
            AddParam(cmd, "ph", req.Phone ?? "");
            AddParam(cmd, "em", req.Email ?? "");
            AddParam(cmd, "rl", req.RoleLabel ?? "Staff");
            AddParam(cmd, "bf", req.BranchFloor ?? "");
            AddParam(cmd, "act", req.IsActive);
            AddParam(cmd, "perm", permsJson);
            await cmd.ExecuteNonQueryAsync(ct);
            var profile = req with { UserId = userId };
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.StaffPermissionsUpdated,
                new { profile });
            return Results.Ok(profile);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<SkuBatchConfigDto> ReadSkuBatchInternalAsync(
        CatalogDbContext db, Guid tenantId, CancellationToken ct)
    {
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT sku_format_mode, seq_mode, pattern, delimiter, seq_digits, start_seq, scope,
                       batch_format_mode, batch_seq_mode, batch_pattern, batch_prefix, batch_delimiter,
                       batch_seq_digits, batch_start_seq, batch_reset_scope,
                       customer_order_pattern, customer_order_prefix,
                       custom_order_pattern, custom_order_prefix,
                       kaarigar_order_pattern, kaarigar_order_prefix,
                       erp_order_pattern, erp_order_prefix, erp_order_seq_digits, erp_order_start_seq, erp_order_reset_scope
                FROM platform.sku_configs WHERE tenant_id = @t
                """;
            AddParam(cmd, "t", tenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct)) return DefaultSkuBatchConfig();
            return new SkuBatchConfigDto(
                S(r, 0), S(r, 1), S(r, 2), S(r, 3), r.GetInt32(4), r.GetInt32(5), S(r, 6),
                S(r, 7), S(r, 8), S(r, 9), S(r, 10), S(r, 11), r.GetInt32(12), r.GetInt32(13), S(r, 14),
                string.IsNullOrWhiteSpace(S(r, 15)) ? "{PREFIX}-{YYYY}-{RAND}" : S(r, 15),
                string.IsNullOrWhiteSpace(S(r, 16)) ? "ORD" : S(r, 16),
                string.IsNullOrWhiteSpace(S(r, 17)) ? "{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}" : S(r, 17),
                string.IsNullOrWhiteSpace(S(r, 18)) ? "CORD" : S(r, 18),
                string.IsNullOrWhiteSpace(S(r, 19)) ? "{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}" : S(r, 19),
                string.IsNullOrWhiteSpace(S(r, 20)) ? "WO" : S(r, 20),
                string.IsNullOrWhiteSpace(S(r, 21)) ? "{PREFIX}-{YY}{MM}{DD}-{SEQ}" : S(r, 21),
                string.IsNullOrWhiteSpace(S(r, 22)) ? "ERP" : S(r, 22),
                r.IsDBNull(23) ? 4 : r.GetInt32(23),
                r.IsDBNull(24) ? 1 : r.GetInt32(24),
                string.IsNullOrWhiteSpace(S(r, 25)) ? "daily" : S(r, 25));
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static string FormatSku(SkuBatchConfigDto cfg, NextSkuRequest req, int seq, DateTime now)
    {
        var seqStr = FormatSeq(seq, cfg.SeqDigits, cfg.SeqMode == "alphanumeric_base36");
        var outStr = cfg.Pattern
            .Replace("{METAL}", CleanCode(req.MetalCode))
            .Replace("{ITEM}", CleanCode(req.ItemCode))
            .Replace("{DESIGN}", CleanCode(req.DesignCode))
            .Replace("{BRAND}", CleanCode(req.BrandCode))
            .Replace("{PURITY}", CleanCode(req.PurityCode))
            .Replace("{FLOOR}", CleanCode(req.FloorCode))
            .Replace("{YY}", now.ToString("yy"))
            .Replace("{MM}", now.ToString("MM"))
            .Replace("{SEQ}", seqStr);
        if (cfg.Delimiter != "-" && outStr.Contains('-'))
            outStr = outStr.Replace("-", cfg.Delimiter);
        while (!string.IsNullOrEmpty(cfg.Delimiter) && outStr.Contains(cfg.Delimiter + cfg.Delimiter))
            outStr = outStr.Replace(cfg.Delimiter + cfg.Delimiter, cfg.Delimiter);
        if (!string.IsNullOrEmpty(cfg.Delimiter))
            outStr = outStr.Trim(cfg.Delimiter[0]);
        if (cfg.SkuFormatMode == "numeric")
            outStr = new string(outStr.Where(char.IsDigit).ToArray());
        return string.IsNullOrWhiteSpace(outStr) ? seqStr : outStr.ToUpperInvariant();
    }

    private static string FormatBatchNumber(
        SkuBatchConfigDto cfg, int seq, string userName, string floorName, DateTime now)
    {
        var seqStr = FormatSeq(seq, cfg.BatchSeqDigits, cfg.BatchSeqMode == "alphanumeric_base36");
        var outStr = cfg.BatchPattern
            .Replace("{PREFIX}", CleanCode(cfg.BatchPrefix))
            .Replace("{YYYY}", now.ToString("yyyy"))
            .Replace("{YY}", now.ToString("yy"))
            .Replace("{MM}", now.ToString("MM"))
            .Replace("{DD}", now.ToString("dd"))
            .Replace("{USER}", CleanCode(userName))
            .Replace("{FLOOR}", CleanCode(floorName))
            .Replace("{SEQ}", seqStr);
        if (cfg.BatchDelimiter != "-" && outStr.Contains('-'))
            outStr = outStr.Replace("-", cfg.BatchDelimiter);
        while (!string.IsNullOrEmpty(cfg.BatchDelimiter) && outStr.Contains(cfg.BatchDelimiter + cfg.BatchDelimiter))
            outStr = outStr.Replace(cfg.BatchDelimiter + cfg.BatchDelimiter, cfg.BatchDelimiter);
        if (!string.IsNullOrEmpty(cfg.BatchDelimiter))
            outStr = outStr.Trim(cfg.BatchDelimiter[0]);
        if (cfg.BatchFormatMode == "numeric")
            outStr = new string(outStr.Where(char.IsDigit).ToArray());
        return string.IsNullOrWhiteSpace(outStr) ? seqStr : outStr.ToUpperInvariant();
    }

    private static string FormatSeq(int value, int digits, bool base36)
    {
        if (!base36) return value.ToString().PadLeft(digits, '0');
        const string chars = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";
        var n = Math.Max(0, value);
        var buf = new Stack<char>();
        do
        {
            buf.Push(chars[n % 36]);
            n /= 36;
        } while (n > 0);
        return new string(buf.ToArray()).PadLeft(digits, '0');
    }

    private static string CleanCode(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return "";
        return new string(raw.Trim().Where(char.IsLetterOrDigit).ToArray()).ToUpperInvariant();
    }

    private static async Task<Dictionary<string, int>> ReadCounterMapAsync(
        DbConnection conn, Guid tenantId, string col, CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = $"SELECT {col}::text FROM platform.sku_configs WHERE tenant_id = @t";
        AddParam(cmd, "t", tenantId);
        var raw = (await cmd.ExecuteScalarAsync(ct))?.ToString();
        if (string.IsNullOrWhiteSpace(raw)) return new();
        return JsonSerializer.Deserialize<Dictionary<string, int>>(raw) ?? new();
    }

    private static async Task WriteCounterMapAsync(
        DbConnection conn, Guid tenantId, string col, Dictionary<string, int> map, CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = $"""
            INSERT INTO platform.sku_configs (tenant_id, {col}, updated_at)
            VALUES (@t, CAST(@json AS jsonb), now())
            ON CONFLICT (tenant_id) DO UPDATE SET {col} = EXCLUDED.{col}, updated_at = now();
            """;
        AddParam(cmd, "t", tenantId);
        AddParam(cmd, "json", JsonSerializer.Serialize(map));
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static async Task<string> ResolveUserNameAsync(DbConnection conn, Guid? userId, CancellationToken ct)
    {
        if (userId is not { } id || id == Guid.Empty) return "Owner";
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT name FROM identity.users WHERE id = @id LIMIT 1";
        AddParam(cmd, "id", id);
        return (await cmd.ExecuteScalarAsync(ct))?.ToString() ?? "Staff";
    }

    private static CompanySettingsDto EmptyCompany() => new(
        "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", null);

    private static SkuBatchConfigDto DefaultSkuBatchConfig() => new(
        "alphanumeric", "numeric", "{METAL}-{ITEM}-{SEQ}", "-", 4, 1, "per_metal_item",
        "alphanumeric", "numeric", "{PREFIX}-{YY}{MM}{DD}-{SEQ}", "BAT", "-", 3, 1, "daily");

    private static string S(DbDataReader r, int i) => r.IsDBNull(i) ? "" : r.GetString(i);

    private static void AddParam(DbCommand cmd, string name, object? value)
    {
        var p = cmd.CreateParameter();
        p.ParameterName = name;
        p.Value = value ?? DBNull.Value;
        cmd.Parameters.Add(p);
    }
}
