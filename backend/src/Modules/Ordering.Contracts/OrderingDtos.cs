namespace Ordering.Contracts;

public sealed record AddCartItemRequest(Guid ProductId, int Quantity, string? Size, string? Shade);
public sealed record UpdateCartItemRequest(int Quantity, string? Size, string? Shade);
public sealed record CartLineDto(
    Guid LineId, Guid ProductId, string Name, string Brand, string Sku,
    string? ImageUrl, int Quantity, int MinimumOrderQuantity,
    long UnitPrice, long LineTotal, bool PriceChanged, bool InStock,
    string? SelectedSize, string? SelectedShade, int DeliveryDays);
public sealed record CartDto(
    Guid? Id, IReadOnlyList<CartLineDto> Items, long Subtotal, int TotalQuantity,
    string? CouponCode, DateTime UpdatedAt);

public sealed record PlaceOrderRequest(
    Guid ShippingAddressId,
    Guid? BillingAddressId,
    string PaymentMethod,
    string DeliveryOption = "standard",
    bool GiftWrap = false,
    string? GiftNote = null,
    string? BuyerGstin = null);
public sealed record PlacedOrderDto(Guid Id, string OrderNumber, string Status, long Total, string PaymentStatus,
    bool AwaitingStock = false);
public sealed record PlaceOrderResponseDto(
    Guid CheckoutId, IReadOnlyList<PlacedOrderDto> Orders, long GrandTotal,
    bool PaymentRequired, string PaymentMethod, DateTime? PaymentExpiresAt);

// ── Order history (design §7.3) ──────────────────────────────────────────────

public sealed record OrderItemDto(
    Guid Id, Guid ProductId, string Name, string Sku, int Quantity,
    long UnitPrice, long LineTotal, bool Cancelled);

public sealed record OrderSummaryDto(
    Guid Id, string OrderNumber, string Status, string PaymentStatus, string PaymentMethod,
    long Total, int ItemCount, DateTime PlacedAt, IReadOnlyList<OrderItemDto> Items);

public sealed record OrderDetailDto(
    Guid Id, string OrderNumber, string Status, string PaymentStatus, string PaymentMethod,
    string DeliveryOption, string Currency, long Subtotal, long Tax, long Total,
    int ItemCount, string SellerName, bool Cancelable, DateTime PlacedAt, DateTime UpdatedAt,
    IReadOnlyList<OrderItemDto> Items);

/// <summary>Optional body for POST /orders/{id}/cancel — absent/null cancels the whole order.</summary>
public sealed record CancelOrderRequest(IReadOnlyList<Guid>? LineIds, string? Reason = null);

public sealed record OwnerOrderDto(
    Guid Id,
    string OrderNumber,
    Guid CustomerId,
    string CustomerName,
    Guid SellerId,
    string SellerName,
    string DeliveryAddress,
    string Status,
    string PaymentStatus,
    string PaymentMethod,
    long Subtotal,
    long Tax,
    long Total,
    int ItemCount,
    DateTime PlacedAt,
    DateTime UpdatedAt,
    IReadOnlyList<OrderItemDto> Items);

public sealed record UpdateOrderStatusRequest(string? Status);
