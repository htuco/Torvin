using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddAnomalyReview : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "ReviewNote",
                table: "TransactionAnomalies",
                type: "nvarchar(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "ReviewOutcome",
                table: "TransactionAnomalies",
                type: "int",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "ReviewedAt",
                table: "TransactionAnomalies",
                type: "datetime2",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "ReviewedByUserId",
                table: "TransactionAnomalies",
                type: "int",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_TransactionAnomalies_ReviewedByUserId",
                table: "TransactionAnomalies",
                column: "ReviewedByUserId");

            migrationBuilder.AddCheckConstraint(
                name: "CK_TransactionAnomalies_ReviewOutcome",
                table: "TransactionAnomalies",
                sql: "[ReviewOutcome] BETWEEN 1 AND 2");

            migrationBuilder.AddForeignKey(
                name: "FK_TransactionAnomalies_Users_ReviewedByUserId",
                table: "TransactionAnomalies",
                column: "ReviewedByUserId",
                principalTable: "Users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_TransactionAnomalies_Users_ReviewedByUserId",
                table: "TransactionAnomalies");

            migrationBuilder.DropIndex(
                name: "IX_TransactionAnomalies_ReviewedByUserId",
                table: "TransactionAnomalies");

            migrationBuilder.DropCheckConstraint(
                name: "CK_TransactionAnomalies_ReviewOutcome",
                table: "TransactionAnomalies");

            migrationBuilder.DropColumn(
                name: "ReviewNote",
                table: "TransactionAnomalies");

            migrationBuilder.DropColumn(
                name: "ReviewOutcome",
                table: "TransactionAnomalies");

            migrationBuilder.DropColumn(
                name: "ReviewedAt",
                table: "TransactionAnomalies");

            migrationBuilder.DropColumn(
                name: "ReviewedByUserId",
                table: "TransactionAnomalies");
        }
    }
}
