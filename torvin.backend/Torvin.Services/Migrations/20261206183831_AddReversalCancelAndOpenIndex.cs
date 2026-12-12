using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddReversalCancelAndOpenIndex : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_ReversalRequests_TransactionId",
                table: "ReversalRequests");

            migrationBuilder.DropCheckConstraint(
                name: "CK_ReversalRequests_Status",
                table: "ReversalRequests");

            migrationBuilder.CreateIndex(
                name: "IX_ReversalRequests_TransactionId",
                table: "ReversalRequests",
                column: "TransactionId",
                unique: true,
                filter: "[Status] IN (1, 2, 3)");

            migrationBuilder.AddCheckConstraint(
                name: "CK_ReversalRequests_Status",
                table: "ReversalRequests",
                sql: "[Status] BETWEEN 1 AND 4");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_ReversalRequests_TransactionId",
                table: "ReversalRequests");

            migrationBuilder.DropCheckConstraint(
                name: "CK_ReversalRequests_Status",
                table: "ReversalRequests");

            migrationBuilder.CreateIndex(
                name: "IX_ReversalRequests_TransactionId",
                table: "ReversalRequests",
                column: "TransactionId");

            migrationBuilder.AddCheckConstraint(
                name: "CK_ReversalRequests_Status",
                table: "ReversalRequests",
                sql: "[Status] BETWEEN 1 AND 3");
        }
    }
}
