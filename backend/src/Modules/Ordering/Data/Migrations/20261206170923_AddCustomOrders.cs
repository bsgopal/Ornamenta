using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Ordering.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddCustomOrders : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AlterDatabase()
                .Annotation("Npgsql:Enum:ordering.custom_order_status", "draft,submitted,under_review,approved,rejected,converted_to_shop_order")
                .Annotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .Annotation("Npgsql:PostgresExtension:citext", ",,")
                .OldAnnotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .OldAnnotation("Npgsql:PostgresExtension:citext", ",,");

            migrationBuilder.AddColumn<bool>(
                name: "awaiting_stock",
                schema: "ordering",
                table: "orders",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.CreateTable(
                name: "custom_orders",
                schema: "ordering",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    custom_order_number = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    tenant_id = table.Column<Guid>(type: "uuid", nullable: false),
                    customer_id = table.Column<Guid>(type: "uuid", nullable: false),
                    customer_name = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: false),
                    customer_phone = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    status = table.Column<string>(type: "text", nullable: false, defaultValue: "draft"),
                    review_notes = table.Column<string>(type: "character varying(2000)", maxLength: 2000, nullable: true),
                    estimated_total_minor = table.Column<long>(type: "bigint", nullable: true),
                    expected_delivery_date = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    reviewed_by = table.Column<Guid>(type: "uuid", nullable: true),
                    reviewed_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    created_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false, defaultValueSql: "now()"),
                    updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false, defaultValueSql: "now()"),
                    assigned_shop_order_id = table.Column<Guid>(type: "uuid", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_custom_orders", x => x.id);
                    table.CheckConstraint("ck_custom_orders_status", "status in ('draft','submitted','under_review','approved','rejected','converted_to_shop_order')");
                });

            migrationBuilder.CreateTable(
                name: "custom_order_items",
                schema: "ordering",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    custom_order_id = table.Column<Guid>(type: "uuid", nullable: false),
                    item_name = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: false),
                    category = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: true),
                    metal = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: true),
                    purity = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: true),
                    design_reference = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    design_images_json = table.Column<string>(type: "text", nullable: true),
                    design_videos_json = table.Column<string>(type: "text", nullable: true),
                    gross_weight_grams = table.Column<double>(type: "double precision", nullable: true),
                    net_weight_grams = table.Column<double>(type: "double precision", nullable: true),
                    stone_details = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    stone_weight_grams = table.Column<double>(type: "double precision", nullable: true),
                    stone_count = table.Column<int>(type: "integer", nullable: true),
                    making_charges = table.Column<double>(type: "double precision", nullable: true),
                    stone_charges = table.Column<double>(type: "double precision", nullable: true),
                    estimated_rate_per_gram = table.Column<double>(type: "double precision", nullable: true),
                    estimated_total = table.Column<double>(type: "double precision", nullable: true),
                    notes = table.Column<string>(type: "character varying(2000)", maxLength: 2000, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_custom_order_items", x => x.id);
                    table.ForeignKey(
                        name: "fk_custom_order_items_custom_orders_custom_order_id",
                        column: x => x.custom_order_id,
                        principalSchema: "ordering",
                        principalTable: "custom_orders",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "ix_custom_order_items_custom_order_id",
                schema: "ordering",
                table: "custom_order_items",
                column: "custom_order_id");

            migrationBuilder.CreateIndex(
                name: "ix_custom_orders_custom_order_number",
                schema: "ordering",
                table: "custom_orders",
                column: "custom_order_number",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_custom_orders_customer",
                schema: "ordering",
                table: "custom_orders",
                columns: new[] { "customer_id", "created_at", "id" },
                descending: new[] { false, true, true });

            migrationBuilder.CreateIndex(
                name: "ix_custom_orders_tenant_id_status",
                schema: "ordering",
                table: "custom_orders",
                columns: new[] { "tenant_id", "status" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "custom_order_items",
                schema: "ordering");

            migrationBuilder.DropTable(
                name: "custom_orders",
                schema: "ordering");

            migrationBuilder.DropColumn(
                name: "awaiting_stock",
                schema: "ordering",
                table: "orders");

            migrationBuilder.AlterDatabase()
                .Annotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .Annotation("Npgsql:PostgresExtension:citext", ",,")
                .OldAnnotation("Npgsql:Enum:ordering.custom_order_status", "draft,submitted,under_review,approved,rejected,converted_to_shop_order")
                .OldAnnotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .OldAnnotation("Npgsql:PostgresExtension:citext", ",,");
        }
    }
}
