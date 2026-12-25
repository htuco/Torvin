using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddExpiredCardStatus : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.InsertData(
                table: "CardStatuses",
                columns: new[] { "Id", "Code", "CreatedAt", "Description", "ModifiedAt", "Name" },
                values: new object[] { 7, "Expired", new DateTime(2026, 1, 1, 0, 0, 0, 0, DateTimeKind.Utc), "Kartici je prošao datum isteka.", new DateTime(2026, 1, 1, 0, 0, 0, 0, DateTimeKind.Utc), "Istekla" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DeleteData(
                table: "CardStatuses",
                keyColumn: "Id",
                keyValue: 7);
        }
    }
}
