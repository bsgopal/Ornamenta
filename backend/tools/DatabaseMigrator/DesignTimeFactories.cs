using BuildingBlocks.Data;
using BuildingBlocks.Data.Platform;
using Catalog.Data;
using Content.Data;
using Engagement.Data;
using Identity.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;
using Ordering.Data;
using Payments.Data;
using Promotions.Data;

namespace DatabaseMigrator;

internal static class DesignTimeHelper
{
    public const string DummyConnection =
        "Host=127.0.0.1;Port=5432;Database=jewelryb2b;Username=jewelry;Password=jewelry";

    public static DbContextOptions<T> Options<T>() where T : DbContext =>
        new DbContextOptionsBuilder<T>()
            .UseNpgsql(DummyConnection)
            .UseSnakeCaseNamingConvention()
            .Options;
}

internal sealed class PlatformDbContextFactory : IDesignTimeDbContextFactory<PlatformDbContext>
{
    public PlatformDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<PlatformDbContext>());
}

internal sealed class IdentityDbContextFactory : IDesignTimeDbContextFactory<IdentityDbContext>
{
    public IdentityDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<IdentityDbContext>(), new FixedTenant(Guid.Empty));
}

internal sealed class CatalogDbContextFactory : IDesignTimeDbContextFactory<CatalogDbContext>
{
    public CatalogDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<CatalogDbContext>(), new FixedTenant(Guid.Empty));
}

internal sealed class OrderingDbContextFactory : IDesignTimeDbContextFactory<OrderingDbContext>
{
    public OrderingDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<OrderingDbContext>(), new FixedTenant(Guid.Empty));
}

internal sealed class PaymentsDbContextFactory : IDesignTimeDbContextFactory<PaymentsDbContext>
{
    public PaymentsDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<PaymentsDbContext>(), new FixedTenant(Guid.Empty));
}

internal sealed class PromotionsDbContextFactory : IDesignTimeDbContextFactory<PromotionsDbContext>
{
    public PromotionsDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<PromotionsDbContext>(), new FixedTenant(Guid.Empty));
}

internal sealed class EngagementDbContextFactory : IDesignTimeDbContextFactory<EngagementDbContext>
{
    public EngagementDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<EngagementDbContext>());
}

internal sealed class ContentDbContextFactory : IDesignTimeDbContextFactory<ContentDbContext>
{
    public ContentDbContext CreateDbContext(string[] args) =>
        new(DesignTimeHelper.Options<ContentDbContext>(), new FixedTenant(Guid.Empty));
}
