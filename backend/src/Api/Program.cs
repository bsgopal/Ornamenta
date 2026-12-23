using System.Security.Claims;
using System.Text.Json.Serialization;
using System.Data.Common;
using BuildingBlocks;
using BuildingBlocks.Idempotency;
using BuildingBlocks.Media;
using BuildingBlocks.Realtime;
using BuildingBlocks.Modules;
using BuildingBlocks.Security;
using Content;
using Catalog;
using Engagement;
using Identity;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Diagnostics.HealthChecks;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.OpenApi;
using Microsoft.EntityFrameworkCore;
using Microsoft.FeatureManagement;
using Microsoft.Extensions.Options;
using Microsoft.OpenApi;
using Microsoft.IdentityModel.Tokens;
using OpenTelemetry;
using OpenTelemetry.Metrics;
using OpenTelemetry.Trace;
using Ordering;
using Payments;
using Promotions;
using Scalar.AspNetCore;
using Serilog;
using Serilog.Events;

Log.Logger = new LoggerConfiguration()
    .MinimumLevel.Information()
    .MinimumLevel.Override("Microsoft.AspNetCore", LogEventLevel.Warning)
    .MinimumLevel.Override("Microsoft.EntityFrameworkCore", LogEventLevel.Warning)
    .MinimumLevel.Override("Microsoft.EntityFrameworkCore.Database.Command", LogEventLevel.Warning)
    .Enrich.FromLogContext()
    .WriteTo.Console(outputTemplate: "[{Timestamp:HH:mm:ss} {Level:u3}] {Message:lj}{NewLine}{Exception}")
    .CreateLogger();

try
{
    var builder = WebApplication.CreateBuilder(new WebApplicationOptions
    {
        Args = args,
        ContentRootPath = AppContext.BaseDirectory
    });
    builder.Services.AddWindowsService(options => options.ServiceName = "OrnamentaApi");
    builder.Host.UseSerilog();

    // Demo mode must never run in production (design §8) — startup fails fast.
    var demoEnabled = bool.TryParse(builder.Configuration["Demo:Enabled"], out var demo) && demo;
    if (builder.Environment.IsProduction() && demoEnabled)
        throw new InvalidOperationException("Demo:Enabled must be false in Production (design §8).");

    builder.Services.AddBuildingBlocks(builder.Configuration);
    builder.Services.AddAppHealthChecks(builder.Configuration);

    IModule[] modules =
    [
        new IdentityModule(),
        new CatalogModule(),
        new OrderingModule(),
        new PaymentsModule(),
        new PromotionsModule(),
        new EngagementModule(),
        new ContentModule()
    ];
    foreach (var module in modules)
        module.AddModule(builder.Services, builder.Configuration);

    // AuthN/AuthZ (design §8): RS256 JWT with rotating keys from Identity's RsaKeyProvider.
    builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer();
    builder.Services.AddOptions<JwtBearerOptions>(JwtBearerDefaults.AuthenticationScheme)
        .Configure<TokenValidationParameters>((options, validation) =>
        {
            // Claims stay exactly as issued: sub, role, tenant, seller_id (§8).
            options.MapInboundClaims = false;
            options.TokenValidationParameters = validation;
            options.TokenValidationParameters.NameClaimType = "sub";
            options.TokenValidationParameters.RoleClaimType = "role";
            options.Events = new JwtBearerEvents
            {
                OnMessageReceived = context =>
                {
                    var accessToken = context.Request.Query["access_token"];
                    if (!string.IsNullOrEmpty(accessToken) &&
                        context.Request.Path.StartsWithSegments("/api/v1/realtime"))
                    {
                        context.Token = accessToken;
                    }
                    return Task.CompletedTask;
                },
                OnChallenge = async context =>
                {
                    context.HandleResponse();
                    context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                    await context.Response.WriteAsJsonAsync(Problem(
                        "https://tools.ietf.org/html/rfc9110#section-15.5.2",
                        "Unauthorized", 401, "A valid access token is required.",
                        "unauthorized", context.HttpContext.TraceIdentifier));
                },
                OnForbidden = async context =>
                {
                    context.Response.StatusCode = StatusCodes.Status403Forbidden;
                    await context.Response.WriteAsJsonAsync(Problem(
                        "https://tools.ietf.org/html/rfc9110#section-15.5.4",
                        "Forbidden", 403, "You do not have access to this resource.",
                        "forbidden", context.HttpContext.TraceIdentifier));
                }
            };
        });

    builder.Services.AddAuthorization(options =>
    {
        // Policy name ("SellerOwner") vs role value ("seller_owner") — mapped explicitly (§8).
        var policyRoles = new Dictionary<string, string>
        {
            [AuthPolicies.Customer] = Roles.Customer,
            [AuthPolicies.SellerOwner] = Roles.SellerOwner,
            [AuthPolicies.SellerStaff] = Roles.SellerStaff,
            [AuthPolicies.Admin] = Roles.Admin,
            [AuthPolicies.Support] = Roles.Support
        };
        foreach (var (policy, role) in policyRoles)
            options.AddPolicy(policy, policyBuilder => policyBuilder.RequireAssertion(context =>
                context.User.Identity?.IsAuthenticated == true &&
                // A super admin (admin role) can exercise every console policy,
                // including seller-owner operations.
                (HasRole(context.User, role) ||
                 (role != Roles.Admin && HasRole(context.User, Roles.Admin)))));
    });

    // JSON: camelCase (default), nulls omitted (design §12).
    builder.Services.ConfigureHttpJsonOptions(o =>
        o.SerializerOptions.DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull);

    // CORS for the Flutter console (design §8).
    //
    // Development accepts any origin on purpose: the console is served on
    // whatever port `flutter run` / the static host picks, and a rejected
    // preflight never shows up as a request in the API log — it looks exactly
    // like "I created data but nothing reached the database". Production
    // keeps the explicit allow-list (and stays disabled when unconfigured).
    var corsOrigins = builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? [];
    var devCors = builder.Environment.IsDevelopment();
    if (devCors || corsOrigins.Length > 0)
        builder.Services.AddCors(options => options.AddPolicy("console", policy =>
        {
            if (devCors)
                policy.AllowAnyOrigin();
            else
                policy.WithOrigins(corsOrigins);
            policy.AllowAnyHeader().AllowAnyMethod();
        }));

    builder.Services.AddFeatureManagement();

    // Brotli/gzip (design §12-12) — configure Fastest level to keep CPU per response low
    // under concurrency while preserving payload compression on all API JSON responses.
    builder.Services.Configure<Microsoft.AspNetCore.ResponseCompression.BrotliCompressionProviderOptions>(options =>
        options.Level = System.IO.Compression.CompressionLevel.Fastest);
    builder.Services.Configure<Microsoft.AspNetCore.ResponseCompression.GzipCompressionProviderOptions>(options =>
        options.Level = System.IO.Compression.CompressionLevel.Fastest);
    builder.Services.AddResponseCompression(options => options.EnableForHttps = true);

    // OpenAPI (design §13-5) — built-in generator, JWT bearer scheme, Scalar UI at /scalar.
    builder.Services.AddOpenApi(options => options.AddDocumentTransformer((document, _, _) =>
    {
        document.Components ??= new OpenApiComponents();
        document.Components.SecuritySchemes ??= new Dictionary<string, IOpenApiSecurityScheme>();
        document.Components.SecuritySchemes["bearer"] = new OpenApiSecurityScheme
        {
            Type = SecuritySchemeType.Http,
            Scheme = "bearer",
            BearerFormat = "JWT",
            Description = "JWT access token (15 min)"
        };
        document.Security ??= [];
        document.Security.Add(new OpenApiSecurityRequirement
        {
            [new OpenApiSecuritySchemeReference("bearer", document)] = []
        });
        return Task.CompletedTask;
    }));

    // Observability (design §14): register instrumentation only when OTLP export is enabled
    // so unconfigured runs avoid per-request Activity/Metric overhead.
    var otlpEndpoint = builder.Configuration["Otlp:Endpoint"]
        ?? Environment.GetEnvironmentVariable("OTEL_EXPORTER_OTLP_ENDPOINT");
    if (!string.IsNullOrWhiteSpace(otlpEndpoint))
    {
        builder.Services.AddOpenTelemetry()
            .WithTracing(tracing => tracing
                .AddAspNetCoreInstrumentation()
                .AddHttpClientInstrumentation()
                .AddOtlpExporter())
            .WithMetrics(metrics => metrics
                .AddAspNetCoreInstrumentation()
                .AddHttpClientInstrumentation()
                .AddOtlpExporter());
    }

    var app = builder.Build();

    // Eagerly build token validation (JWT signing key) so a missing Production key
    // fails at startup, not on the first authenticated request (design §8).
    _ = app.Services.GetRequiredService<TokenValidationParameters>();

    app.UseAppExceptionHandling();
    app.UseSerilogRequestLogging(logging => logging.GetLevel = (context, elapsed, exception) =>
        exception is not null || context.Response.StatusCode >= 500
            ? LogEventLevel.Error
            : elapsed > 1000
                ? LogEventLevel.Warning
                : LogEventLevel.Debug);

    if (!app.Environment.IsDevelopment())
        app.UseHsts();
    app.UseSecurityHeaders();
    app.UseResponseCompression();
    app.UseWebSockets();
    if (devCors || corsOrigins.Length > 0)
        app.UseCors("console");
    app.Use(async (ctx, next) =>
    {
        if (ctx.Request.Path.StartsWithSegments("/api/v1"))
        {
            ctx.Response.Headers.CacheControl = "no-store, no-cache, must-revalidate, max-age=0";
            ctx.Response.Headers.Pragma = "no-cache";
            ctx.Response.Headers.Expires = "0";
        }
        await next();
    });
    app.UseAuthentication();
    app.UseAuthorization();
    app.UseMiddleware<IdempotencyMiddleware>();

    // Local-disk media served directly in dev (design §3.4 — /media).
    if (string.Equals(builder.Configuration["Storage:Provider"] ?? "local", "local", StringComparison.OrdinalIgnoreCase))
    {
        var mediaRoot = Path.GetFullPath(builder.Configuration["Storage:LocalRoot"] ?? "App_Data/media");
        Directory.CreateDirectory(mediaRoot);
        app.UseStaticFiles(new StaticFileOptions
        {
            RequestPath = "/media",
            FileProvider = new Microsoft.Extensions.FileProviders.PhysicalFileProvider(mediaRoot)
        });
    }

    foreach (var module in modules)
        module.MapModule(app);

    app.MapMediaEndpoints();
    Catalog.Endpoints.ProductRichMediaEndpoints.MapProductRichMediaEndpoints(app);
    app.MapRealtimeWebSocket();

    // ------------------------------------------------------------------ Binary Media Endpoints (PostgreSQL BYTEA: Images & Videos)
    app.MapGet("/api/images/{id:guid}", async (HttpContext http, Guid id, string? variant, IConfiguration config, CancellationToken ct) =>
    {
        var connStr = config.GetConnectionString("Postgres");
        using var conn = new Npgsql.NpgsqlConnection(connStr);
        await conn.OpenAsync(ct);

        var normalizedVariant = variant?.Trim().ToLowerInvariant();
        if (normalizedVariant is "thumb" or "medium" or "large")
        {
            await BinaryMediaVariantService.EnsureSchemaAsync(conn, ct);
            using var vcmd = new Npgsql.NpgsqlCommand(
                "SELECT data, content_type FROM catalog.binary_media_variants WHERE media_id = @id AND variant = @variant", conn);
            vcmd.Parameters.AddWithValue("id", id);
            vcmd.Parameters.AddWithValue("variant", normalizedVariant);
            using var vreader = await vcmd.ExecuteReaderAsync(ct);
            if (await vreader.ReadAsync(ct))
            {
                http.Response.Headers.CacheControl = "public, max-age=31536000, immutable";
                var vdata = (byte[])vreader["data"];
                var vtype = vreader["content_type"]?.ToString() ?? "image/webp";
                return Results.File(vdata, vtype, enableRangeProcessing: true);
            }
        }

        using var cmd = new Npgsql.NpgsqlCommand("SELECT data, content_type FROM catalog.binary_media WHERE id = @id", conn);
        cmd.Parameters.AddWithValue("id", id);
        using var reader = await cmd.ExecuteReaderAsync(ct);
        if (await reader.ReadAsync(ct))
        {
            http.Response.Headers.CacheControl = "public, max-age=31536000, immutable";
            var data = (byte[])reader["data"];
            var contentType = reader["content_type"]?.ToString() ?? "image/jpeg";
            return Results.File(data, contentType, enableRangeProcessing: true);
        }
        return Results.NotFound();
    });

    app.MapPost("/api/images", async (HttpRequest req, IFormFile file, IConfiguration config, CancellationToken ct) =>
    {
        if (file is null || file.Length == 0)
            return Results.BadRequest(new { error = "No file uploaded" });

        using var ms = new MemoryStream();
        await file.CopyToAsync(ms, ct);
        var bytes = ms.ToArray();
        var id = Guid.NewGuid();
        var fileName = file.FileName ?? "media.bin";
        var contentType = ResolveMediaContentType(file.ContentType, fileName);
        var alt = req.HasFormContentType && req.Form.TryGetValue("alt", out var altVal)
            ? altVal.ToString().Trim()
            : string.Empty;
        Guid? tenantId = Guid.TryParse(
            req.HttpContext.User.FindFirst("tenant_id")?.Value ?? req.HttpContext.User.FindFirst("tid")?.Value,
            out var parsedTid)
            ? parsedTid
            : null;

        var processed = await BinaryMediaVariantService.ProcessAsync(bytes, contentType, ct);
        var variantsJson = BinaryMediaVariantService.SerializeVariantMeta(id, processed.Variants);

        var connStr = config.GetConnectionString("Postgres");
        using var conn = new Npgsql.NpgsqlConnection(connStr);
        await conn.OpenAsync(ct);
        await BinaryMediaVariantService.EnsureSchemaAsync(conn, ct);
        using var cmd = new Npgsql.NpgsqlCommand("""
            INSERT INTO catalog.binary_media
                (id, tenant_id, data, content_type, filename, alt, width, height, size_bytes, variants_json)
            VALUES
                (@id, @tid, @data, @ctype, @fname, @alt, @w, @h, @size, @vjson::jsonb)
            """, conn);
        cmd.Parameters.AddWithValue("id", id);
        cmd.Parameters.AddWithValue("tid", (object?)tenantId ?? DBNull.Value);
        cmd.Parameters.AddWithValue("data", bytes);
        cmd.Parameters.AddWithValue("ctype", contentType);
        cmd.Parameters.AddWithValue("fname", fileName);
        cmd.Parameters.AddWithValue("alt", alt);
        cmd.Parameters.AddWithValue("w", processed.Width > 0 ? processed.Width : DBNull.Value);
        cmd.Parameters.AddWithValue("h", processed.Height > 0 ? processed.Height : DBNull.Value);
        cmd.Parameters.AddWithValue("size", (long)bytes.Length);
        cmd.Parameters.AddWithValue("vjson", variantsJson);
        await cmd.ExecuteNonQueryAsync(ct);

        foreach (var v in processed.Variants)
        {
            using var vcmd = new Npgsql.NpgsqlCommand("""
                INSERT INTO catalog.binary_media_variants (media_id, variant, data, content_type, width, height, size_bytes)
                VALUES (@mid, @v, @data, @ctype, @w, @h, @size)
                ON CONFLICT (media_id, variant) DO UPDATE SET
                    data = EXCLUDED.data,
                    content_type = EXCLUDED.content_type,
                    width = EXCLUDED.width,
                    height = EXCLUDED.height,
                    size_bytes = EXCLUDED.size_bytes
                """, conn);
            vcmd.Parameters.AddWithValue("mid", id);
            vcmd.Parameters.AddWithValue("v", v.Name);
            vcmd.Parameters.AddWithValue("data", v.Data);
            vcmd.Parameters.AddWithValue("ctype", v.ContentType);
            vcmd.Parameters.AddWithValue("w", v.Width);
            vcmd.Parameters.AddWithValue("h", v.Height);
            vcmd.Parameters.AddWithValue("size", (long)v.Data.Length);
            await vcmd.ExecuteNonQueryAsync(ct);
        }

        var variantUrls = BinaryMediaVariantService.BuildVariantUrls(
            id, processed.Variants.Select(v => v.Name));

        return Results.Ok(new
        {
            id = id,
            url = $"/api/images/{id}",
            thumbUrl = variantUrls.TryGetValue("thumb", out var tu) ? tu : $"/api/images/{id}",
            mediumUrl = variantUrls.TryGetValue("medium", out var mu) ? mu : $"/api/images/{id}",
            largeUrl = variantUrls.TryGetValue("large", out var lu) ? lu : $"/api/images/{id}",
            width = processed.Width,
            height = processed.Height,
            alt = alt,
            filename = fileName,
            contentType = contentType,
            size = bytes.Length,
            variants = variantUrls
        });
    }).DisableAntiforgery();

    app.MapPost("/api/images/base64", async (HttpContext http, ImageBase64Payload payload, IConfiguration config, CancellationToken ct) =>
    {
        if (string.IsNullOrWhiteSpace(payload.Base64))
            return Results.BadRequest(new { error = "Base64 data is required" });

        var rawBase64 = payload.Base64;
        var contentType = payload.ContentType ?? "image/jpeg";
        if (rawBase64.Contains(","))
        {
            var parts = rawBase64.Split(',');
            if (parts[0].Contains(";base64"))
            {
                var match = System.Text.RegularExpressions.Regex.Match(parts[0], @"data:(?<type>.+?);base64");
                if (match.Success) contentType = match.Groups["type"].Value;
            }
            rawBase64 = parts[1];
        }

        var bytes = Convert.FromBase64String(rawBase64);
        var id = Guid.NewGuid();
        var fileName = payload.FileName ?? "media.bin";
        contentType = ResolveMediaContentType(contentType, fileName);
        var alt = payload.Alt?.Trim() ?? string.Empty;
        Guid? tenantId = Guid.TryParse(
            http.User.FindFirst("tenant_id")?.Value ?? http.User.FindFirst("tid")?.Value,
            out var parsedTid)
            ? parsedTid
            : null;

        var processed = await BinaryMediaVariantService.ProcessAsync(bytes, contentType, ct);
        var variantsJson = BinaryMediaVariantService.SerializeVariantMeta(id, processed.Variants);

        var connStr = config.GetConnectionString("Postgres");
        using var conn = new Npgsql.NpgsqlConnection(connStr);
        await conn.OpenAsync(ct);
        await BinaryMediaVariantService.EnsureSchemaAsync(conn, ct);
        using var cmd = new Npgsql.NpgsqlCommand("""
            INSERT INTO catalog.binary_media
                (id, tenant_id, data, content_type, filename, alt, width, height, size_bytes, variants_json)
            VALUES
                (@id, @tid, @data, @ctype, @fname, @alt, @w, @h, @size, @vjson::jsonb)
            """, conn);
        cmd.Parameters.AddWithValue("id", id);
        cmd.Parameters.AddWithValue("tid", (object?)tenantId ?? DBNull.Value);
        cmd.Parameters.AddWithValue("data", bytes);
        cmd.Parameters.AddWithValue("ctype", contentType);
        cmd.Parameters.AddWithValue("fname", fileName);
        cmd.Parameters.AddWithValue("alt", alt);
        cmd.Parameters.AddWithValue("w", processed.Width > 0 ? processed.Width : DBNull.Value);
        cmd.Parameters.AddWithValue("h", processed.Height > 0 ? processed.Height : DBNull.Value);
        cmd.Parameters.AddWithValue("size", (long)bytes.Length);
        cmd.Parameters.AddWithValue("vjson", variantsJson);
        await cmd.ExecuteNonQueryAsync(ct);

        foreach (var v in processed.Variants)
        {
            using var vcmd = new Npgsql.NpgsqlCommand("""
                INSERT INTO catalog.binary_media_variants (media_id, variant, data, content_type, width, height, size_bytes)
                VALUES (@mid, @v, @data, @ctype, @w, @h, @size)
                ON CONFLICT (media_id, variant) DO UPDATE SET
                    data = EXCLUDED.data,
                    content_type = EXCLUDED.content_type,
                    width = EXCLUDED.width,
                    height = EXCLUDED.height,
                    size_bytes = EXCLUDED.size_bytes
                """, conn);
            vcmd.Parameters.AddWithValue("mid", id);
            vcmd.Parameters.AddWithValue("v", v.Name);
            vcmd.Parameters.AddWithValue("data", v.Data);
            vcmd.Parameters.AddWithValue("ctype", v.ContentType);
            vcmd.Parameters.AddWithValue("w", v.Width);
            vcmd.Parameters.AddWithValue("h", v.Height);
            vcmd.Parameters.AddWithValue("size", (long)v.Data.Length);
            await vcmd.ExecuteNonQueryAsync(ct);
        }

        var variantUrls = BinaryMediaVariantService.BuildVariantUrls(
            id, processed.Variants.Select(v => v.Name));

        return Results.Ok(new
        {
            id = id,
            url = $"/api/images/{id}",
            thumbUrl = variantUrls.TryGetValue("thumb", out var tu) ? tu : $"/api/images/{id}",
            mediumUrl = variantUrls.TryGetValue("medium", out var mu) ? mu : $"/api/images/{id}",
            largeUrl = variantUrls.TryGetValue("large", out var lu) ? lu : $"/api/images/{id}",
            width = processed.Width,
            height = processed.Height,
            alt = alt,
            filename = fileName,
            contentType = contentType,
            size = bytes.Length,
            variants = variantUrls
        });
    });

    app.MapHealthChecks("/health", new HealthCheckOptions { Predicate = c => c.Tags.Contains("ready") });
    app.MapHealthChecks("/health/live", new HealthCheckOptions { Predicate = c => c.Tags.Contains("live") });
    app.MapHealthChecks("/health/ready", new HealthCheckOptions { Predicate = c => c.Tags.Contains("ready") });
    app.MapOpenApi();
    app.MapScalarApiReference();
    app.MapGet("/", () => Results.Ok(new
    {
        service = "JewelryB2B API",
        openapi = "/openapi/v1.json",
        docs = "/scalar",
        live = "/health/live"
    }));

    // A wiped database looks exactly like "the app never saves anything": the
    // console renders, the forms accept input, the rows simply are not there.
    // Say it out loud at startup instead of making the operator debug a
    // phantom bug for an hour.
    await EnsureBootstrapSuperAdminAsync(app);
    await WarnIfBusinessDataLooksGoneAsync(app);

    await app.RunAsync();
    return 0;
}
catch (Exception ex)
{
    Log.Fatal(ex, "API terminated unexpectedly");
    return 1;
}
finally
{
    Log.CloseAndFlush();
}

static bool HasRole(ClaimsPrincipal user, string role) =>
    user.Claims.Any(c =>
        (c.Type == "role" || c.Type == System.Security.Claims.ClaimTypes.Role) &&
        string.Equals(c.Value, role, StringComparison.OrdinalIgnoreCase));

/// <summary>
/// Complains loudly when accounts exist but every business table is empty —
/// the signature of a truncate/drop performed outside the application, which
/// otherwise presents as "the app is not saving my data".
/// </summary>
static async Task EnsureBootstrapSuperAdminAsync(WebApplication app)
{
    var rawPhone = app.Configuration["Bootstrap:SuperAdminPhone"]?.Trim();
    if (string.IsNullOrWhiteSpace(rawPhone)) return;

    try
    {
        var digits = new string(rawPhone.Where(char.IsDigit).ToArray());
        var normalizedPhone = digits.Length == 10 ? $"+91{digits}" : (rawPhone.StartsWith('+') ? rawPhone : $"+{digits}");
        var local10 = digits.Length >= 10 ? digits[^10..] : digits;
        var tenantId = Guid.TryParse(app.Configuration["Tenants:DefaultId"], out var configuredTenant)
            ? configuredTenant
            : Guid.Parse("11111111-1111-4111-8111-111111111111");

        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<Catalog.Data.CatalogDbContext>();
        if (!db.Database.IsRelational()) return;

        var conn = db.Database.GetDbConnection();
        var close = conn.State != System.Data.ConnectionState.Open;
        if (close) await conn.OpenAsync();
        try
        {
            var hasAdmin = await ExecuteScalarLongAsync(conn, """
                SELECT count(*)
                FROM identity.users u
                JOIN identity.user_roles ur ON ur.user_id = u.id
                JOIN identity.roles r ON r.id = ur.role_id
                WHERE u.tenant_id = @tenantId
                  AND u.is_active = true
                  AND r.name IN ('admin', 'seller_owner')
                """, ("tenantId", tenantId));
            if (hasAdmin > 0) return;

            await ExecuteNonQueryAsync(conn, """
                INSERT INTO platform.tenants (id, name, business_type, status, created_at)
                VALUES (@tenantId, 'Ornamenta Jewellery', 'fine_jewellery', 'active', now())
                ON CONFLICT (id) DO NOTHING;

                INSERT INTO identity.roles (id, name) VALUES
                    ('01a20224-fa97-7853-81bb-bfdf9ce0e206', 'customer'),
                    ('01a20224-fabd-7e26-984a-7ca377493578', 'seller_owner'),
                    ('01a20224-fabe-72bf-84b0-9b4bf702600e', 'admin'),
                    ('01a20224-fabe-74e1-947b-ba138611a763', 'seller_staff'),
                    ('01a20224-fabe-7a01-9f00-112233445566', 'kaarigar'),
                    ('01a20224-fabe-7e65-a0f1-9fbe03123fbd', 'support')
                ON CONFLICT (name) DO NOTHING;
                """, ("tenantId", tenantId));

            var sellerId = await ExecuteScalarGuidAsync(conn, """
                SELECT id FROM identity.sellers
                WHERE tenant_id = @tenantId
                ORDER BY is_platform DESC, created_at ASC
                LIMIT 1
                """, ("tenantId", tenantId));

            if (sellerId is null)
            {
                sellerId = Guid.Parse("22222222-2222-4222-8222-222222222222");
                await ExecuteNonQueryAsync(conn, """
                    INSERT INTO identity.sellers (id, tenant_id, name, state_code, is_platform, is_verified, status, created_at)
                    VALUES (@sellerId, @tenantId, 'Ornamenta Jewellery', '33', true, true, 'active', now())
                    ON CONFLICT (id) DO NOTHING
                    """, ("sellerId", sellerId.Value), ("tenantId", tenantId));
            }

            var userId = await ExecuteScalarGuidAsync(conn, """
                SELECT id FROM identity.users
                WHERE tenant_id = @tenantId AND phone IN (@phone, @local10)
                LIMIT 1
                """, ("tenantId", tenantId), ("phone", normalizedPhone), ("local10", local10));

            if (userId is null)
            {
                var email = $"owner.{local10}@ornamenta.local";
                var seedId = Guid.Parse("01a23d44-7887-75f9-856e-1acce744b0d1");
                await ExecuteNonQueryAsync(conn, """
                    INSERT INTO identity.users (id, tenant_id, seller_id, name, email, phone, phone_verified_at, is_active, created_at, updated_at)
                    VALUES (@id, @tenantId, @sellerId, 'Super Admin', @email, @phone, now(), true, now(), now())
                    ON CONFLICT DO NOTHING
                    """, ("id", seedId), ("tenantId", tenantId), ("sellerId", sellerId.Value), ("email", email), ("phone", normalizedPhone));

                userId = await ExecuteScalarGuidAsync(conn, """
                    SELECT id FROM identity.users
                    WHERE tenant_id = @tenantId AND (phone IN (@phone, @local10) OR email = @email)
                    LIMIT 1
                    """, ("tenantId", tenantId), ("phone", normalizedPhone), ("local10", local10), ("email", email));
            }

            if (userId is not null)
            {
                await ExecuteNonQueryAsync(conn, """
                    INSERT INTO identity.user_roles (user_id, role_id)
                    SELECT @userId, id FROM identity.roles WHERE name IN ('seller_owner', 'admin')
                    ON CONFLICT DO NOTHING
                    """, ("userId", userId.Value));
            }

            app.Logger.LogInformation("Verified default bootstrap Super Admin account for {Phone}.", normalizedPhone);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }
    catch (Exception ex)
    {
        app.Logger.LogWarning(ex, "Bootstrap Super Admin check could not run.");
    }

    static void AddParams(DbCommand cmd, (string Name, object Value)[] parameters)
    {
        foreach (var (name, value) in parameters)
        {
            var p = cmd.CreateParameter();
            p.ParameterName = name;
            p.Value = value;
            cmd.Parameters.Add(p);
        }
    }

    static async Task ExecuteNonQueryAsync(DbConnection conn, string sql, params (string Name, object Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        AddParams(cmd, parameters);
        await cmd.ExecuteNonQueryAsync();
    }

    static async Task<long> ExecuteScalarLongAsync(DbConnection conn, string sql, params (string Name, object Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        AddParams(cmd, parameters);
        var res = await cmd.ExecuteScalarAsync();
        return res is long l ? l : Convert.ToInt64(res ?? 0L);
    }

    static async Task<Guid?> ExecuteScalarGuidAsync(DbConnection conn, string sql, params (string Name, object Value)[] parameters)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        AddParams(cmd, parameters);
        var res = await cmd.ExecuteScalarAsync();
        return res is Guid g ? g : null;
    }
}

static async Task WarnIfBusinessDataLooksGoneAsync(WebApplication app)
{
    try
    {
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<Catalog.Data.CatalogDbContext>();
        if (!db.Database.IsRelational()) return;

        var conn = db.Database.GetDbConnection();
        var close = conn.State != System.Data.ConnectionState.Open;
        if (close) await conn.OpenAsync();
        try
        {
            var accounts = await ScalarAsync(conn, "SELECT count(*) FROM identity.users");
            if (accounts == 0) return; // fresh database — seeding simply has not run yet

            var tables = new List<string>();
            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    SELECT n.nspname || '.' || c.relname
                    FROM pg_class c
                    JOIN pg_namespace n ON n.oid = c.relnamespace
                    WHERE c.relkind = 'r'
                      AND n.nspname IN ('catalog', 'ordering', 'payments', 'workshop')
                      AND c.relname <> '__EFMigrationsHistory'
                    ORDER BY 1
                    """;
                await using var reader = await cmd.ExecuteReaderAsync();
                while (await reader.ReadAsync()) tables.Add(reader.GetString(0));
            }

            if (tables.Count == 0) return;

            var empty = new List<string>();
            foreach (var table in tables)
                if (await ScalarAsync(conn, $"SELECT count(*) FROM {table}") == 0)
                    empty.Add(table);

            if (empty.Count == tables.Count)
            {
                app.Logger.LogCritical(
                    "ALL {Count} business tables are empty while {Accounts} account(s) exist. " +
                    "Products, orders, customers and masters are gone — the database was truncated or " +
                    "dropped outside the application. Restore a dump with backend/scripts/backup_db.ps1 " +
                    "or re-run backend/seed_master_data.sql and seed_products.sql.",
                    tables.Count, accounts);
            }
            else if (empty.Count > 0)
            {
                app.Logger.LogWarning(
                    "{Empty} of {Total} business tables are empty ({Sample}). If rows you created are " +
                    "missing, they may have been removed outside the application.",
                    empty.Count, tables.Count, string.Join(", ", empty.Take(5)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }
    catch (Exception ex)
    {
        app.Logger.LogWarning(ex, "Startup data-integrity check could not run.");
    }

    static async Task<long> ScalarAsync(DbConnection conn, string sql)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        var result = await cmd.ExecuteScalarAsync();
        return result is long value ? value : Convert.ToInt64(result ?? 0L);
    }
}

static ProblemDetails Problem(string type, string title, int status, string detail, string code, string traceId) => new()
{
    Type = type,
    Title = title,
    Status = status,
    Detail = detail,
    Instance = traceId,
    Extensions =
    {
        ["code"] = code,
        ["traceId"] = traceId
    }
};

static string ResolveMediaContentType(string? incoming, string fileName)
{
    var trimmed = (incoming ?? "").Trim();
    if (!string.IsNullOrEmpty(trimmed) &&
        !trimmed.Equals("application/octet-stream", StringComparison.OrdinalIgnoreCase))
    {
        return trimmed;
    }
    var ext = Path.GetExtension(fileName).ToLowerInvariant();
    return ext switch
    {
        ".png" => "image/png",
        ".webp" => "image/webp",
        ".gif" => "image/gif",
        ".avif" => "image/avif",
        ".svg" => "image/svg+xml",
        ".bmp" => "image/bmp",
        ".ico" => "image/x-icon",
        ".heic" => "image/heic",
        ".heif" => "image/heif",
        ".mp4" or ".m4v" => "video/mp4",
        ".webm" => "video/webm",
        ".mov" => "video/quicktime",
        ".avi" => "video/x-msvideo",
        _ => "image/jpeg",
    };
}

/// <summary>HTTP hygiene (design §8): sniffing, framing and referrer hardening.</summary>
internal static class ApiSecurityHeadersExtensions
{
    public static IApplicationBuilder UseSecurityHeaders(this IApplicationBuilder app) =>
        app.Use(async (context, next) =>
        {
            context.Response.OnStarting(() =>
            {
                var headers = context.Response.Headers;
                headers["X-Content-Type-Options"] = "nosniff";
                headers["X-Frame-Options"] = "DENY";
                headers["Referrer-Policy"] = "strict-origin-when-cross-origin";
                headers["X-Permitted-Cross-Domain-Policies"] = "none";
                headers.Append("Vary", "Accept-Encoding");

                if (HttpMethods.IsGet(context.Request.Method) &&
                    context.Response.StatusCode == StatusCodes.Status200OK &&
                    !headers.ContainsKey("Cache-Control"))
                {
                    var path = context.Request.Path;
                    if (path.StartsWithSegments("/api/v1/owner", StringComparison.OrdinalIgnoreCase) ||
                        path.StartsWithSegments("/api/v1/me", StringComparison.OrdinalIgnoreCase) ||
                        path.StartsWithSegments("/api/v1/kaarigar", StringComparison.OrdinalIgnoreCase) ||
                        path.StartsWithSegments("/api/v1/orders", StringComparison.OrdinalIgnoreCase) ||
                        path.StartsWithSegments("/api/v1/auth", StringComparison.OrdinalIgnoreCase))
                    {
                        headers["Cache-Control"] = "private, no-store";
                    }
                    else if (path.StartsWithSegments("/api/v1/products", StringComparison.OrdinalIgnoreCase) ||
                             path.StartsWithSegments("/api/v1/categories", StringComparison.OrdinalIgnoreCase) ||
                             path.StartsWithSegments("/api/v1/collections", StringComparison.OrdinalIgnoreCase) ||
                             path.StartsWithSegments("/api/v1/masters", StringComparison.OrdinalIgnoreCase) ||
                             path.StartsWithSegments("/api/v1/trending", StringComparison.OrdinalIgnoreCase) ||
                             path.StartsWithSegments("/api/v1/meta/gold-rates", StringComparison.OrdinalIgnoreCase))
                    {
                        headers["Cache-Control"] = "public, max-age=10, stale-while-revalidate=30";
                    }
                }
                return Task.CompletedTask;
            });
            await next();
        });
}

public sealed record ImageBase64Payload(string Base64, string? ContentType, string? FileName, string? Alt = null);
