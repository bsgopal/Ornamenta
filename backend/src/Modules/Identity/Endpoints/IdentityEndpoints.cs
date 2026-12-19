using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using FluentValidation;
using Identity.Accounts;
using Identity.Auth;
using Identity.Data;
using Identity.Data.Entities;
using Identity.Tokens;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Identity.Endpoints;

/// <summary>Design §7.1 — auth endpoints (anonymous) + account endpoints (authenticated) + admin review.</summary>
public static class IdentityEndpoints
{
    public static IEndpointRouteBuilder MapIdentityEndpoints(this IEndpointRouteBuilder endpoints, bool demoEnabled)
    {
        MapAuth(endpoints, demoEnabled);
        MapAccount(endpoints);
        MapBuyer(endpoints);
        MapAdmin(endpoints);
        return endpoints;
    }

    private static void MapAuth(IEndpointRouteBuilder endpoints, bool demoEnabled)
    {
        var g = endpoints.MapGroup("/api/v1/auth");

        g.MapPost("/register", async (
            RegisterRequest body, IValidator<RegisterRequest> validator, AuthService auth,
            HttpContext ctx, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            var (device, ua, ip) = ClientInfo(ctx);
            return Results.Ok(await auth.RegisterAsync(body, device, ua, ip, ct));
        });

        g.MapPost("/login", async (
            LoginRequest body, IValidator<LoginRequest> validator, AuthService auth,
            HttpContext ctx, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            var (device, ua, ip) = ClientInfo(ctx);
            return Results.Ok(await auth.LoginAsync(body, device, ua, ip, ct));
        });

        g.MapPost("/otp/request", async (
            OtpRequest body, IValidator<OtpRequest> validator, IOtpService otp, AuthService auth,
            HttpContext ctx, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            var (user, role) = await auth.ValidatePhoneRegisteredAsync(body.Phone, body.Role, ct);
            try
            {
                await otp.IssueAsync(AuthService.NormalizePhone(body.Phone), ctx.Connection.RemoteIpAddress?.ToString(), ct);
            }
            catch (DomainException) when (demoEnabled)
            {
                // Allow repeat QA OTP requests in dev once DB user existence is confirmed.
            }
            return Results.Accepted(value: new
            {
                status = "sent",
                userId = user.Id,
                userName = user.Name,
                email = user.Email,
                role,
            });
        });

        var owner = endpoints.MapGroup("/api/v1/owner").RequireAuthorization(AuthPolicies.SellerOwner);
        owner.MapPost("/team-members", async (
            OwnerTeamMemberRequest body, AuthService auth, ICurrentUser current, CancellationToken ct) =>
            Results.Ok(await auth.ProvisionTeamMemberAsync(body, current.SellerId, ct)));

        g.MapPost("/otp/verify", async (
            OtpVerifyRequest body, IValidator<OtpVerifyRequest> validator, AuthService auth,
            HttpContext ctx, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            var (device, ua, ip) = ClientInfo(ctx);
            return Results.Ok(await auth.VerifyOtpAsync(body, device, ua, ip, ct));
        });

        g.MapPost("/refresh", async (
            RefreshRequest body, IValidator<RefreshRequest> validator, AuthService auth,
            HttpContext ctx, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            var ua = ctx.Request.Headers.UserAgent.ToString();
            var ip = ctx.Connection.RemoteIpAddress?.ToString();
            return Results.Ok(await auth.RefreshAsync(body with { DeviceId = body.DeviceId ?? ctx.Request.Headers["X-Device-Id"].FirstOrDefault() }, ua, ip, ct));
        });

        g.MapPost("/logout", async (
            LogoutRequest body, IValidator<LogoutRequest> validator, AuthService auth, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            await auth.LogoutAsync(body.RefreshToken, ct);
            return Results.Ok(new { status = "ok" });
        });

        g.MapPost("/forgot-password", async (
            ForgotPasswordRequest body, IValidator<ForgotPasswordRequest> validator, AuthService auth, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            await auth.ForgotPasswordAsync(body.Email, ct);
            return Results.Accepted(value: new { status = "accepted" });
        });

        g.MapPost("/reset-password", async (
            ResetPasswordRequest body, IValidator<ResetPasswordRequest> validator, AuthService auth, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            await auth.ResetPasswordAsync(body, ct);
            return Results.Ok(new { status = "ok" });
        });

        if (demoEnabled)
        {
            g.MapPost("/demo", async (AuthService auth, HttpContext ctx, CancellationToken ct) =>
            {
                var (device, ua, ip) = ClientInfo(ctx);
                return Results.Ok(await auth.DemoLoginAsync(device, ua, ip, ct));
            });
        }

        g.MapGet("/jwks", (Tokens.RsaKeyProvider keys) => Results.Ok(keys.CreateJwks()));
    }

    private static void MapAccount(IEndpointRouteBuilder endpoints)
    {
        var me = endpoints.MapGroup("/api/v1/me").RequireAuthorization();

        me.MapGet("", (AccountService account, CancellationToken ct) => account.GetMeDtoAsync(ct));

        me.MapPatch("", async (
            UpdateProfileRequest body,
            AccountService account,
            ICurrentUser current,
            ITenantContext tenant,
            IRealtimeEventPublisher realtime,
            CancellationToken ct) =>
        {
            if (body.Name is null && body.Phone is null && body.Email is null)
                throw BuildingBlocks.Errors.DomainException.Validation("request", "Provide at least one field to update.");
            var profile = await account.PatchMeAsync(body, ct);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.UserProfileUpdated,
                new { userId = current.UserId, profile },
                new RealtimeAudience(UserId: current.UserId),
                CancellationToken.None);
            return profile;
        });

        me.MapGet("/addresses", (AccountService account, CancellationToken ct) => account.ListAddressesAsync(ct));

        me.MapPost("/addresses", async (
            AddressRequest body,
            IValidator<AddressRequest> validator,
            AccountService account,
            ICurrentUser current,
            ITenantContext tenant,
            IRealtimeEventPublisher realtime,
            CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            if (body.Id is not null)
                throw BuildingBlocks.Errors.DomainException.Validation("id", "Remove the id when creating an address.");
            var address = await account.UpsertAddressAsync(body, ct);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.AddressCreated,
                new { userId = current.UserId, address },
                new RealtimeAudience(UserId: current.UserId),
                CancellationToken.None);
            return Results.Ok(address);
        });

        me.MapPut("/addresses", async (
            AddressRequest body,
            IValidator<AddressRequest> validator,
            AccountService account,
            ICurrentUser current,
            ITenantContext tenant,
            IRealtimeEventPublisher realtime,
            CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            if (body.Id is null)
                throw BuildingBlocks.Errors.DomainException.Validation("id", "id is required to update an address.");
            var address = await account.UpsertAddressAsync(body, ct);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.AddressUpdated,
                new { userId = current.UserId, address },
                new RealtimeAudience(UserId: current.UserId),
                CancellationToken.None);
            return Results.Ok(address);
        });

        me.MapDelete("/addresses/{id:guid}", async (
            Guid id,
            AccountService account,
            ICurrentUser current,
            ITenantContext tenant,
            IRealtimeEventPublisher realtime,
            CancellationToken ct) =>
        {
            await account.DeleteAddressAsync(id, ct);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.AddressDeleted,
                new { userId = current.UserId, addressId = id },
                new RealtimeAudience(UserId: current.UserId),
                CancellationToken.None);
            return Results.NoContent();
        });

        me.MapPost("/devices", async (DeviceRequest body, AccountService account, CancellationToken ct) =>
        {
            await account.RegisterDeviceAsync(body, ct);
            return Results.Ok(new { status = "ok" });
        });

        me.MapDelete("/devices", async (string token, AccountService account, CancellationToken ct) =>
        {
            await account.RemoveDeviceAsync(token, ct);
            return Results.NoContent();
        });
    }

    private static void MapBuyer(IEndpointRouteBuilder endpoints)
    {
        var buyer = endpoints.MapGroup("/api/v1/buyer").RequireAuthorization();

        buyer.MapGet("/profile", (AccountService account, CancellationToken ct) => account.GetBuyerProfileAsync(ct));

        buyer.MapPut("/profile", async (
            BuyerProfileUpsertRequest body,
            AccountService account,
            ICurrentUser current,
            ITenantContext tenant,
            IRealtimeEventPublisher realtime,
            CancellationToken ct) =>
        {
            if (string.IsNullOrWhiteSpace(body.BusinessName))
                throw BuildingBlocks.Errors.DomainException.Validation("businessName", "Business name is required.");
            var profile = await account.UpsertBuyerProfileAsync(body, ct);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.BuyerProfileUpdated,
                new { userId = current.UserId, profile },
                new RealtimeAudience(UserId: current.UserId),
                CancellationToken.None);
            return profile;
        });
    }

    private static void MapAdmin(IEndpointRouteBuilder endpoints)
    {
        var admin = endpoints.MapGroup("/api/v1/admin").RequireAuthorization(AuthPolicies.Admin);

        admin.MapGet("/buyers", async (IdentityDbContext db, CancellationToken ct) =>
        {
            var buyers = await (
                from profile in db.BuyerProfiles.AsNoTracking()
                join user in db.Users.AsNoTracking() on profile.UserId equals user.Id
                orderby user.CreatedAt descending
                select new AdminBuyerDto(user.Id, user.Name, user.Email, user.Phone,
                    profile.BusinessName, profile.GstIn, profile.Pan, profile.KycStatus, user.CreatedAt)
            ).ToListAsync(ct);
            return Results.Ok(buyers);
        });

        admin.MapPost("/buyers/{userId:guid}/kyc", async (
            Guid userId, UpdateKycRequest body, IValidator<UpdateKycRequest> validator,
            IdentityDbContext db, ICurrentUser current, ITenantContext tenant,
            IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await validator.EnsureValidAsync(body, ct);
            var status = body.Status!.Trim().ToLowerInvariant();

            var profile = await db.BuyerProfiles.FirstOrDefaultAsync(p => p.UserId == userId, ct);
            if (profile is null)
            {
                var user = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId, ct)
                    ?? throw DomainException.NotFound("Buyer", userId);
                profile = new BuyerProfile { UserId = user.Id, BusinessName = user.Name, KycStatus = status };
                db.BuyerProfiles.Add(profile);
            }
            else
            {
                profile.KycStatus = status;
            }
            profile.KycReviewedBy = current.UserId;
            profile.KycReviewedAt = DateTime.UtcNow;

            await db.SaveChangesAsync(ct);
            var result = new BuyerProfileDto(profile.UserId, profile.BusinessName, profile.GstIn,
                profile.Pan, profile.KycStatus, profile.KycMediaIds, profile.CreditLimitMinor,
                profile.PaymentTermsDays);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.BuyerProfileUpdated,
                new { userId = profile.UserId, profile = result },
                new RealtimeAudience(UserId: profile.UserId),
                CancellationToken.None);
            return Results.Ok(result);
        });
    }

    private static (string? Device, string UserAgent, string? Ip) ClientInfo(HttpContext ctx) =>
    (
        ctx.Request.Headers["X-Device-Id"].FirstOrDefault(),
        ctx.Request.Headers.UserAgent.ToString(),
        ctx.Connection.RemoteIpAddress?.ToString()
    );
}
