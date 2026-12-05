using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddMoneyRequestCancelAndReason : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "CK_MoneyRequests_Status",
                table: "MoneyRequests");

            migrationBuilder.AddColumn<string>(
                name: "RejectionReason",
                table: "MoneyRequests",
                type: "nvarchar(200)",
                maxLength: 200,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_MoneyRequests_RequesterUserId_PayerUserId",
                table: "MoneyRequests",
                columns: new[] { "RequesterUserId", "PayerUserId" },
                unique: true,
                filter: "[Status] IN (1, 2)");

            migrationBuilder.AddCheckConstraint(
                name: "CK_MoneyRequests_Status",
                table: "MoneyRequests",
                sql: "[Status] BETWEEN 1 AND 5");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_MoneyRequests_RequesterUserId_PayerUserId",
                table: "MoneyRequests");

            migrationBuilder.DropCheckConstraint(
                name: "CK_MoneyRequests_Status",
                table: "MoneyRequests");

            migrationBuilder.DropColumn(
                name: "RejectionReason",
                table: "MoneyRequests");

            migrationBuilder.AddCheckConstraint(
                name: "CK_MoneyRequests_Status",
                table: "MoneyRequests",
                sql: "[Status] BETWEEN 1 AND 4");
        }
    }
}
