using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Ordering.Data.Migrations
{
    /// <inheritdoc />
    public partial class SyncOrderingModel : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AlterDatabase()
                .Annotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .Annotation("Npgsql:PostgresExtension:citext", ",,")
                .OldAnnotation("Npgsql:Enum:ordering.custom_order_status", "draft,submitted,under_review,approved,rejected,converted_to_shop_order")
                .OldAnnotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .OldAnnotation("Npgsql:PostgresExtension:citext", ",,");

            migrationBuilder.AlterColumn<string>(
                name: "order_number",
                schema: "ordering",
                table: "orders",
                type: "character varying(120)",
                maxLength: 120,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "character varying(30)",
                oldMaxLength: 30);

            migrationBuilder.AlterColumn<string>(
                name: "status",
                schema: "ordering",
                table: "custom_orders",
                type: "text",
                nullable: false,
                defaultValue: "draft",
                oldClrType: typeof(int),
                oldType: "integer",
                oldDefaultValue: 0);

            migrationBuilder.AlterColumn<string>(
                name: "custom_order_number",
                schema: "ordering",
                table: "custom_orders",
                type: "character varying(120)",
                maxLength: 120,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "character varying(30)",
                oldMaxLength: 30);

            migrationBuilder.AlterColumn<string>(
                name: "design_videos_json",
                schema: "ordering",
                table: "custom_order_items",
                type: "text",
                nullable: true,
                oldClrType: typeof(string),
                oldType: "jsonb",
                oldNullable: true);

            migrationBuilder.AlterColumn<string>(
                name: "design_images_json",
                schema: "ordering",
                table: "custom_order_items",
                type: "text",
                nullable: true,
                oldClrType: typeof(string),
                oldType: "jsonb",
                oldNullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AlterDatabase()
                .Annotation("Npgsql:Enum:ordering.custom_order_status", "draft,submitted,under_review,approved,rejected,converted_to_shop_order")
                .Annotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .Annotation("Npgsql:PostgresExtension:citext", ",,")
                .OldAnnotation("Npgsql:Enum:ordering.order_status", "placed,confirmed,packed,shipped,out_for_delivery,delivered,cancelled,returned")
                .OldAnnotation("Npgsql:PostgresExtension:citext", ",,");

            migrationBuilder.AlterColumn<string>(
                name: "order_number",
                schema: "ordering",
                table: "orders",
                type: "character varying(30)",
                maxLength: 30,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "character varying(120)",
                oldMaxLength: 120);

            migrationBuilder.AlterColumn<int>(
                name: "status",
                schema: "ordering",
                table: "custom_orders",
                type: "integer",
                nullable: false,
                defaultValue: 0,
                oldClrType: typeof(string),
                oldType: "text",
                oldDefaultValue: "draft");

            migrationBuilder.AlterColumn<string>(
                name: "custom_order_number",
                schema: "ordering",
                table: "custom_orders",
                type: "character varying(30)",
                maxLength: 30,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "character varying(120)",
                oldMaxLength: 120);

            migrationBuilder.AlterColumn<string>(
                name: "design_videos_json",
                schema: "ordering",
                table: "custom_order_items",
                type: "jsonb",
                nullable: true,
                oldClrType: typeof(string),
                oldType: "text",
                oldNullable: true);

            migrationBuilder.AlterColumn<string>(
                name: "design_images_json",
                schema: "ordering",
                table: "custom_order_items",
                type: "jsonb",
                nullable: true,
                oldClrType: typeof(string),
                oldType: "text",
                oldNullable: true);
        }
    }
}
