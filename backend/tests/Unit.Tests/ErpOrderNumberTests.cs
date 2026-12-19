using System.Text.RegularExpressions;
using Catalog.Endpoints;
using Shouldly;

namespace Unit.Tests;

public class ErpOrderNumberTests
{
    [Fact]
    public void CustomerFacingOrderNumber_KeepsCustomerFormatWithoutSequentialCounter()
    {
        var now = new DateTime(2026, 12, 11, 18, 30, 45, DateTimeKind.Utc);
        var a = OrderNumberGenerator.GenerateCustomerFacingOrderNumber(now);
        var b = OrderNumberGenerator.GenerateCustomerFacingOrderNumber(now);

        Regex.IsMatch(a, @"^ORD-2026-[A-F0-9]{6}$").ShouldBeTrue();
        Regex.IsMatch(b, @"^ORD-2026-[A-F0-9]{6}$").ShouldBeTrue();
        a.ShouldNotBe(b);
    }

    [Fact]
    public void CustomOrderNumber_IncludesCustomerIdTokenAndDateTime()
    {
        var now = new DateTime(2026, 12, 11, 18, 30, 45, DateTimeKind.Utc);
        var customerId = "01a2512b-92bc-7258-ad00-433e2571e63a";
        var code = OrderNumberGenerator.GenerateCustomOrderNumber(customerId, now);

        code.ShouldStartWith("CORD-71E63A-20261211183045-");
        code.ShouldContain("20261211183045");
    }

    [Fact]
    public void WorkshopOrderNumber_IncludesKaarigarCustomerIdsAndDateTime()
    {
        var now = new DateTime(2026, 12, 11, 18, 30, 45, DateTimeKind.Utc);
        var linked = OrderNumberGenerator.GenerateWorkshopOrderNumber("KAR-09", "cust-abc123", now);
        var stockLot = OrderNumberGenerator.GenerateWorkshopOrderNumber("KAR-09", null, now);

        linked.ShouldStartWith("WO-KAR09-STABC123-20261211183045-");
        stockLot.ShouldStartWith("WO-KAR09-20261211183045-");
    }

    [Fact]
    public void ConfiguredOrderNumberPatterns_ApplyDynamicPrefixSeqAndDateTokens()
    {
        var now = new DateTime(2026, 12, 11, 18, 30, 45, DateTimeKind.Utc);
        var cust = OrderNumberGenerator.GenerateCustomerFacingOrderNumber(
            now, pattern: "{PREFIX}-{YY}{MM}-{SEQ}", prefix: "orn", seq: 17, seqDigits: 5);
        var erp = OrderNumberGenerator.GenerateErpOrderNumber(
            42, now, pattern: "{PREFIX}-{YY}{MM}{DD}-{SEQ}", prefix: "erp", seqDigits: 4);
        var wo = OrderNumberGenerator.GenerateWorkshopOrderNumber(
            "KAAR-12", "cust-998877", now, pattern: "{PREFIX}-{KAARIGARID}-{YY}{MM}{DD}-{SEQ}", prefix: "job", seq: 9, seqDigits: 3);

        cust.ShouldBe("ORN-2612-00017");
        erp.ShouldBe("ERP-261211-0042");
        wo.ShouldBe("JOB-KAAR12-261211-009");
    }

    [Fact]
    public void RoleScrubbers_HideErpAndCrossPartyIdentifiers()
    {
        var erpCustomerOrder = new ErpCustomerOrderDto(
            Guid.NewGuid(), "ORD-2026-ABCDEF", Guid.NewGuid(), "Arul", "9999999999",
            "reservation", "fixed_rate", 7200, null, 0, "confirmed", "pending",
            1000, 30, 1030, 500, 530, 0, null, 0, null, null, null, "", true, DateTime.UtcNow,
            default, Array.Empty<ErpOrderItemDto>(), Array.Empty<CustomerPaymentLogDto>(),
            LinkedWorkshopOrderNumbers: "WO-KAR01-20261211-ABC",
            ErpOrderNumber: "ERP-261211-0001");

        var custScrubbed = ErpBillingAndOrdersEndpoints.ScrubForCustomer(erpCustomerOrder);
        custScrubbed.LinkedWorkshopOrderNumbers.ShouldBe("");
        custScrubbed.ErpOrderNumber.ShouldBe("");
        custScrubbed.OrderNumber.ShouldBe("ORD-2026-ABCDEF");

        var workshopOrder = new WorkshopOrderDto(
            Guid.NewGuid(), "WO-KAR01-20261211-ABC", Guid.NewGuid(), "Arul",
            "KAR01", "Ramesh", "issued", "GOLD", "22K", "7113", 10, 0, 0,
            DateTime.UtcNow, null, null, null, "", Array.Empty<WorkshopMaterialDto>(), 0, 0,
            CustomerOrderNumber: "ORD-2026-ABCDEF",
            CustomOrderNumber: "CORD-71E63A-20261211183045-1234",
            ErpOrderNumber: "ERP-261211-0001");

        var kaarigarScrubbed = WorkshopEndpoints.ScrubForKaarigar(workshopOrder);
        kaarigarScrubbed.CustomerName.ShouldBe("");
        kaarigarScrubbed.CustomerOrderNumber.ShouldBe("");
        kaarigarScrubbed.CustomOrderNumber.ShouldBe("");
        kaarigarScrubbed.ErpOrderNumber.ShouldBe("");
        kaarigarScrubbed.OrderNumber.ShouldBe("WO-KAR01-20261211-ABC");
    }
}
