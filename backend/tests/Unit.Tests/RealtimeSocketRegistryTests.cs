using System.Net.WebSockets;
using System.Text;
using BuildingBlocks.Realtime;
using Microsoft.Extensions.Logging.Abstractions;

namespace Unit.Tests;

public sealed class RealtimeSocketRegistryTests
{
    [Fact]
    public async Task PublishAsync_matches_only_explicit_audience_ids()
    {
        var registry = new RealtimeSocketRegistry(
            NullLogger<RealtimeSocketRegistry>.Instance);
        var tenantId = Guid.NewGuid();
        var userId = Guid.NewGuid();
        var otherUserId = Guid.NewGuid();
        var sellerId = Guid.NewGuid();
        var userSocket = new RecordingWebSocket();
        var otherUserSocket = new RecordingWebSocket();
        var sellerSocket = new RecordingWebSocket();

        registry.Register(tenantId, userId, null, userSocket);
        registry.Register(tenantId, otherUserId, null, otherUserSocket);
        registry.Register(tenantId, otherUserId, sellerId, sellerSocket);

        await registry.PublishAsync(
            tenantId,
            "user.profile.updated",
            new { value = "private" },
            new RealtimeAudience(UserId: userId));

        Assert.Single(userSocket.Messages);
        Assert.Empty(otherUserSocket.Messages);
        Assert.Empty(sellerSocket.Messages);

        await registry.PublishAsync(
            tenantId,
            "erp.customer.updated",
            new { value = "seller-only" },
            new RealtimeAudience(SellerId: sellerId));

        Assert.Single(userSocket.Messages);
        Assert.Empty(otherUserSocket.Messages);
        Assert.Single(sellerSocket.Messages);

        await registry.PublishAsync(
            tenantId,
            "erp.private.empty-audience",
            new { value = "must not broadcast" },
            new RealtimeAudience());

        Assert.Single(userSocket.Messages);
        Assert.Empty(otherUserSocket.Messages);
        Assert.Single(sellerSocket.Messages);
    }

    [Fact]
    public async Task IncludeTenantStaff_reaches_all_sellers_and_kaarigars_across_different_seller_ids()
    {
        var registry = new RealtimeSocketRegistry(
            NullLogger<RealtimeSocketRegistry>.Instance);
        var tenantId = Guid.NewGuid();
        var ownerSellerId = Guid.NewGuid();
        var kaarigarSellerId = Guid.NewGuid();
        var ownerSocket = new RecordingWebSocket();
        var kaarigarSocket = new RecordingWebSocket();
        var customerSocket = new RecordingWebSocket();

        registry.Register(tenantId, Guid.NewGuid(), ownerSellerId, ownerSocket, isStaffOrSeller: true);
        registry.Register(tenantId, Guid.NewGuid(), kaarigarSellerId, kaarigarSocket, isStaffOrSeller: true);
        registry.Register(tenantId, Guid.NewGuid(), null, customerSocket, isStaffOrSeller: false);

        await registry.PublishAsync(
            tenantId,
            RealtimeEventNames.WorkshopOrderCreated,
            new { orderNumber = "WO-101" },
            new RealtimeAudience(IncludeTenantStaff: true));

        Assert.Single(ownerSocket.Messages);
        Assert.Single(kaarigarSocket.Messages);
        Assert.Empty(customerSocket.Messages);
    }

    [Fact]
    public async Task IncludeTenantOwners_excludes_kaarigars_and_customers()
    {
        var registry = new RealtimeSocketRegistry(
            NullLogger<RealtimeSocketRegistry>.Instance);
        var tenantId = Guid.NewGuid();
        var ownerSocket = new RecordingWebSocket();
        var kaarigarSocket = new RecordingWebSocket();
        var customerSocket = new RecordingWebSocket();

        registry.Register(tenantId, Guid.NewGuid(), Guid.NewGuid(), ownerSocket, isStaffOrSeller: true, isErpStaff: true);
        registry.Register(tenantId, Guid.NewGuid(), null, kaarigarSocket, isStaffOrSeller: true, isErpStaff: false);
        registry.Register(tenantId, Guid.NewGuid(), null, customerSocket, isStaffOrSeller: false, isErpStaff: false);

        await registry.PublishAsync(
            tenantId,
            RealtimeEventNames.CustomOrderCreated,
            new { id = "CO-101" },
            new RealtimeAudience(IncludeTenantOwners: true));

        Assert.Single(ownerSocket.Messages);
        Assert.Empty(kaarigarSocket.Messages);
        Assert.Empty(customerSocket.Messages);
    }

    private sealed class RecordingWebSocket : WebSocket
    {
        public List<string> Messages { get; } = [];

        public override WebSocketCloseStatus? CloseStatus => null;
        public override string? CloseStatusDescription => null;
        public override WebSocketState State => WebSocketState.Open;
        public override string? SubProtocol => null;

        public override void Abort() { }
        public override void Dispose() { }
        public override Task CloseAsync(
            WebSocketCloseStatus closeStatus,
            string? statusDescription,
            CancellationToken cancellationToken) => Task.CompletedTask;
        public override Task CloseOutputAsync(
            WebSocketCloseStatus closeStatus,
            string? statusDescription,
            CancellationToken cancellationToken) => Task.CompletedTask;
        public override Task<WebSocketReceiveResult> ReceiveAsync(
            ArraySegment<byte> buffer,
            CancellationToken cancellationToken) =>
            throw new NotSupportedException();
        public override Task SendAsync(
            ArraySegment<byte> buffer,
            WebSocketMessageType messageType,
            bool endOfMessage,
            CancellationToken cancellationToken)
        {
            Messages.Add(Encoding.UTF8.GetString(buffer));
            return Task.CompletedTask;
        }
    }
}
