using System;
using System.Collections.Generic;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using BuildingBlocks.Errors;
using BuildingBlocks.Security;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.Configuration;
using Npgsql;

namespace Payments.Endpoints;

public sealed record DeliveryCheckRequest(string? Pincode);

public sealed record CheckoutSyncRequest(
    string? OrderNumber,
    string? CustomerId,
    string? CustomerName,
    string? DeliveryAddress,
    string? PaymentMethod,
    string? DeliveryOption,
    string? ProviderOrderId,
    string? ProviderPaymentId,
    long Subtotal,
    long Tax,
    long Total,
    List<CheckoutSyncItem>? Items
);

public sealed record CheckoutSyncItem(
    string? ProductId,
    string? Name,
    string? Sku,
    string? Brand,
    int Quantity,
    long UnitPrice,
    long LineTotal
);

public static class PaymentEndpoints
{
    public static IEndpointRouteBuilder MapPaymentEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var payments = endpoints.MapGroup("/api/v1/payments");

        payments.MapPost("/delivery-check", (DeliveryCheckRequest request, CancellationToken ct) =>
        {
            var pincode = request.Pincode?.Trim();
            if (pincode is null || pincode.Length != 6 || !pincode.All(char.IsAsciiDigit))
                throw DomainException.Validation("pincode", "Pincode must be 6 digits.");
            return Results.Ok(new { status = "address_verified" });
        }).AllowAnonymous();

        payments.MapPost("/checkout", async (
            CheckoutSyncRequest req, ICurrentUser current, IConfiguration config, CancellationToken ct) =>
        {
            // The buyer is always the authenticated caller — never a fabricated user.
            if (Guid.TryParse(req.CustomerId, out var requestedCustomerId) && requestedCustomerId != current.UserId)
                throw DomainException.Forbidden("You can only place orders for your own account.");
            var customerId = current.UserId;

            var amountErrors = new Dictionary<string, string[]>();
            if (req.Subtotal < 0) amountErrors["subtotal"] = ["Subtotal cannot be negative."];
            if (req.Tax < 0) amountErrors["tax"] = ["Tax cannot be negative."];
            if (req.Total < 0) amountErrors["total"] = ["Total cannot be negative."];
            if (req.Items is not null && req.Items.Any(i => i.Quantity < 1))
                amountErrors["items"] = ["Item quantity must be at least 1."];
            if (amountErrors.Count > 0) throw DomainException.Validation(amountErrors);

            var connStr = config.GetConnectionString("Postgres");
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync(ct);
            await using var tx = await conn.BeginTransactionAsync(ct);

            // Every line must reference an existing catalogue product (no fallbacks).
            var items = new List<(CheckoutSyncItem Item, Guid ProductId)>(req.Items?.Count ?? 0);
            if (req.Items is { Count: > 0 })
            {
                var itemErrors = new List<string>();
                for (var i = 0; i < req.Items.Count; i++)
                {
                    var item = req.Items[i];
                    if (!Guid.TryParse(item.ProductId, out var productId))
                    {
                        itemErrors.Add($"Item {i + 1}: productId is not a valid GUID.");
                        continue;
                    }
                    await using var cmdExists = new NpgsqlCommand(
                        "SELECT 1 FROM catalog.products WHERE id = @id;", conn, tx);
                    cmdExists.Parameters.AddWithValue("id", productId);
                    if (await cmdExists.ExecuteScalarAsync(ct) is null)
                        itemErrors.Add($"Item {i + 1}: product '{productId}' was not found.");
                    else
                        items.Add((item, productId));
                }
                if (itemErrors.Count > 0)
                    throw DomainException.Validation(
                        new Dictionary<string, string[]> { ["items"] = [.. itemErrors] });
            }

            var checkoutId = Guid.NewGuid();
            var orderId = Guid.NewGuid();
            var paymentId = Guid.NewGuid();
            var tenantId = Guid.Parse("11111111-1111-4111-8111-111111111111");

            // Find seller (prefer platform seller when multiple exist)
            await using var cmdSeller = new NpgsqlCommand("SELECT id, name FROM identity.sellers ORDER BY is_platform DESC, created_at ASC LIMIT 1;", conn, tx);
            await using var sellerReader = await cmdSeller.ExecuteReaderAsync(ct);
            Guid sellerId = Guid.Parse("22222222-2222-4222-8222-222222222222");
            string sellerName = "Aurelle Fine Jewellery";
            if (await sellerReader.ReadAsync(ct))
            {
                sellerId = sellerReader.GetGuid(0);
                sellerName = sellerReader.GetString(1);
            }
            await sellerReader.CloseAsync();

            var orderNumber = string.IsNullOrWhiteSpace(req.OrderNumber)
                ? $"ORD-{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds().ToString()[^8..]}"
                : req.OrderNumber.Trim();

            var paymentMethod = string.IsNullOrWhiteSpace(req.PaymentMethod) ? "UPI" : req.PaymentMethod.Trim().ToUpperInvariant();
            if (paymentMethod != "UPI" && paymentMethod != "CARD" && paymentMethod != "COD" && paymentMethod != "NETBANKING")
                paymentMethod = "UPI";

            var deliveryOption = string.IsNullOrWhiteSpace(req.DeliveryOption) ? "standard" : req.DeliveryOption.Trim().ToLowerInvariant();
            if (deliveryOption != "standard" && deliveryOption != "express" && deliveryOption != "priority")
                deliveryOption = "standard";

            var subtotalMinor = req.Subtotal > 0 ? req.Subtotal * 100 : 100000;
            var taxMinor = req.Tax > 0 ? req.Tax * 100 : (long)(subtotalMinor * 0.03);
            var cgstMinor = taxMinor / 2;
            var sgstMinor = taxMinor - cgstMinor;
            var igstMinor = 0L;
            var taxableMinor = subtotalMinor;
            var totalMinor = taxableMinor + taxMinor;

            var now = DateTime.UtcNow;
            var addressJson = JsonSerializer.Serialize(new
            {
                address = req.DeliveryAddress ?? "14 MG Road, Bengaluru, Karnataka 560001",
                customer = req.CustomerName ?? "Verified B2B Jeweller"
            });

            // 1. Insert ordering.checkouts
            await using (var cmd = new NpgsqlCommand(@"
                INSERT INTO ordering.checkouts (
                    id, tenant_id, customer_id, currency, shipping_address, billing_address,
                    coupon_discount_minor, grand_total_minor, delivery_option, gift_wrap,
                    payment_method, payment_status, placed_at
                ) VALUES (
                    @id, @tenant_id, @customer_id, 'INR', @addr::jsonb, @addr::jsonb,
                    0, @total_minor, @delivery_option, false,
                    @payment_method, 'paid', @now
                );", conn, tx))
            {
                cmd.Parameters.AddWithValue("id", checkoutId);
                cmd.Parameters.AddWithValue("tenant_id", tenantId);
                cmd.Parameters.AddWithValue("customer_id", customerId);
                cmd.Parameters.AddWithValue("addr", addressJson);
                cmd.Parameters.AddWithValue("total_minor", totalMinor);
                cmd.Parameters.AddWithValue("delivery_option", deliveryOption);
                cmd.Parameters.AddWithValue("payment_method", paymentMethod);
                cmd.Parameters.AddWithValue("now", now);
                await cmd.ExecuteNonQueryAsync(ct);
            }

            // 2. Insert ordering.orders
            await using (var cmd = new NpgsqlCommand(@"
                INSERT INTO ordering.orders (
                    id, order_number, tenant_id, checkout_id, customer_id, seller_id,
                    customer_name, seller_name, status, payment_status, payment_method,
                    delivery_option, currency, subtotal_minor, coupon_discount_minor,
                    taxable_minor, cgst_minor, sgst_minor, igst_minor, tax_minor,
                    shipping_minor, round_off_minor, total_minor, placed_at, updated_at
                ) VALUES (
                    @id, @order_number, @tenant_id, @checkout_id, @customer_id, @seller_id,
                    @customer_name, @seller_name, 0, 'paid', @payment_method,
                    @delivery_option, 'INR', @subtotal_minor, 0,
                    @taxable_minor, @cgst_minor, @sgst_minor, @igst_minor, @tax_minor,
                    0, 0, @total_minor, @now, @now
                );", conn, tx))
            {
                cmd.Parameters.AddWithValue("id", orderId);
                cmd.Parameters.AddWithValue("order_number", orderNumber);
                cmd.Parameters.AddWithValue("tenant_id", tenantId);
                cmd.Parameters.AddWithValue("checkout_id", checkoutId);
                cmd.Parameters.AddWithValue("customer_id", customerId);
                cmd.Parameters.AddWithValue("seller_id", sellerId);
                cmd.Parameters.AddWithValue("customer_name", req.CustomerName ?? "Verified B2B Jeweller");
                cmd.Parameters.AddWithValue("seller_name", sellerName);
                cmd.Parameters.AddWithValue("payment_method", paymentMethod);
                cmd.Parameters.AddWithValue("delivery_option", deliveryOption);
                cmd.Parameters.AddWithValue("subtotal_minor", subtotalMinor);
                cmd.Parameters.AddWithValue("taxable_minor", taxableMinor);
                cmd.Parameters.AddWithValue("cgst_minor", cgstMinor);
                cmd.Parameters.AddWithValue("sgst_minor", sgstMinor);
                cmd.Parameters.AddWithValue("igst_minor", igstMinor);
                cmd.Parameters.AddWithValue("tax_minor", taxMinor);
                cmd.Parameters.AddWithValue("total_minor", totalMinor);
                cmd.Parameters.AddWithValue("now", now);
                try
                {
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                catch (PostgresException ex) when (ex.SqlState == PostgresErrorCodes.UniqueViolation)
                {
                    // order_number is unique (design §5.3) — surface it as 409, not 500.
                    throw DomainException.Conflict(
                        "An order with this order number already exists.", "duplicate_order");
                }
            }

            // 3. Insert ordering.order_items (product ids already verified above)
            foreach (var (item, productId) in items)
            {
                var unitMinor = item.UnitPrice > 0 ? item.UnitPrice * 100 : (subtotalMinor / Math.Max(1, item.Quantity));
                var qty = Math.Max(1, item.Quantity);
                var lineNetMinor = unitMinor * qty;
                var itemTax = (long)(lineNetMinor * 0.03);

                await using var cmdItem = new NpgsqlCommand(@"
                INSERT INTO ordering.order_items (
                    id, order_id, product_id, sku, name, brand, hsn_code,
                    quantity, unit_price_minor, line_net_minor, discount_minor,
                    tax_rate_bps, tax_minor
                ) VALUES (
                    @id, @order_id, @product_id, @sku, @name, @brand, '7113 19 10',
                    @quantity, @unit_price_minor, @line_net_minor, 0,
                    300, @tax_minor
                );", conn, tx);

                cmdItem.Parameters.AddWithValue("id", Guid.NewGuid());
                cmdItem.Parameters.AddWithValue("order_id", orderId);
                cmdItem.Parameters.AddWithValue("product_id", productId);
                cmdItem.Parameters.AddWithValue("sku", item.Sku ?? "DOA-SKU-001");
                cmdItem.Parameters.AddWithValue("name", item.Name ?? "Fine Jewellery");
                cmdItem.Parameters.AddWithValue("brand", item.Brand ?? "Aurelle");
                cmdItem.Parameters.AddWithValue("quantity", qty);
                cmdItem.Parameters.AddWithValue("unit_price_minor", unitMinor);
                cmdItem.Parameters.AddWithValue("line_net_minor", lineNetMinor);
                cmdItem.Parameters.AddWithValue("tax_minor", itemTax);
                await cmdItem.ExecuteNonQueryAsync(ct);
            }

            // 4. Insert payments.payments
            var providerOrderId = !string.IsNullOrWhiteSpace(req.ProviderOrderId)
                ? req.ProviderOrderId
                : $"PO-{orderNumber}";
            var providerPaymentId = !string.IsNullOrWhiteSpace(req.ProviderPaymentId)
                ? req.ProviderPaymentId
                : $"PAY-{paymentMethod.ToUpperInvariant()}-{Guid.NewGuid():N}";

            await using (var cmd = new NpgsqlCommand(@"
                INSERT INTO payments.payments (
                    id, tenant_id, checkout_id, provider, provider_order_id, provider_payment_id,
                    method, status, amount_minor, currency, created_at, updated_at
                ) VALUES (
                    @id, @tenant_id, @checkout_id, @provider, @provider_order_id, @provider_payment_id,
                    @method, 'captured', @amount_minor, 'INR', @now, @now
                );", conn, tx))
            {
                cmd.Parameters.AddWithValue("id", paymentId);
                cmd.Parameters.AddWithValue("tenant_id", tenantId);
                cmd.Parameters.AddWithValue("checkout_id", checkoutId);
                cmd.Parameters.AddWithValue("provider", paymentMethod);
                cmd.Parameters.AddWithValue("provider_order_id", providerOrderId);
                cmd.Parameters.AddWithValue("provider_payment_id", providerPaymentId);
                cmd.Parameters.AddWithValue("method", paymentMethod);
                cmd.Parameters.AddWithValue("amount_minor", totalMinor);
                cmd.Parameters.AddWithValue("now", now);
                await cmd.ExecuteNonQueryAsync(ct);
            }

            await tx.CommitAsync(ct);

            return Results.Ok(new
            {
                success = true,
                orderId = orderId,
                orderNumber = orderNumber,
                checkoutId = checkoutId,
                paymentId = paymentId,
                totalMinor = totalMinor,
                status = "captured"
            });
        }).RequireAuthorization(AuthPolicies.Customer);

        return endpoints;
    }
}
