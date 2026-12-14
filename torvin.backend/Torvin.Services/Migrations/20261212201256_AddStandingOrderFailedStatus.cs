using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddStandingOrderFailedStatus : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "CK_StandingOrders_Status",
                table: "StandingOrders");

            migrationBuilder.AddCheckConstraint(
                name: "CK_StandingOrders_Status",
                table: "StandingOrders",
                sql: "[Status] BETWEEN 1 AND 5");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "CK_StandingOrders_Status",
                table: "StandingOrders");

            migrationBuilder.AddCheckConstraint(
                name: "CK_StandingOrders_Status",
                table: "StandingOrders",
                sql: "[Status] BETWEEN 1 AND 4");
        }
    }
}
