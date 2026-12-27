using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddUniqueReferenceNames : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateIndex(
                name: "IX_TransactionTypes_Name",
                table: "TransactionTypes",
                column: "Name",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_TransactionStatuses_Name",
                table: "TransactionStatuses",
                column: "Name",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_Currencies_Name",
                table: "Currencies",
                column: "Name",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_CardStatuses_Name",
                table: "CardStatuses",
                column: "Name",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_TransactionTypes_Name",
                table: "TransactionTypes");

            migrationBuilder.DropIndex(
                name: "IX_TransactionStatuses_Name",
                table: "TransactionStatuses");

            migrationBuilder.DropIndex(
                name: "IX_Currencies_Name",
                table: "Currencies");

            migrationBuilder.DropIndex(
                name: "IX_CardStatuses_Name",
                table: "CardStatuses");
        }
    }
}
