using BuildingBlocks;
using BuildingBlocks.Modules;
using Ordering.Cart;
using Ordering.Checkout;
using Ordering.Data;
using Ordering.Endpoints;
using Ordering.Orders;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Ordering;

public sealed class OrderingModule : IModule
{
    public string Name => "Ordering";

    public void AddModule(IServiceCollection services, IConfiguration configuration)
    {
        services.AddModuleDbContext<OrderingDbContext>(configuration);
        services.AddScoped<CartService>();
        services.AddScoped<CheckoutService>();
        services.AddScoped<OrderService>();
    }

    public void MapModule(IEndpointRouteBuilder endpoints)
    {
        endpoints.MapCartEndpoints();
        endpoints.MapCheckoutEndpoints();
        endpoints.MapOrderEndpoints();
        // Ordering endpoints are added in Step 6 (design §7.3).
    }
}
