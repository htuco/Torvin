using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddNewsNotifiedAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "NotifiedAt",
                table: "News",
                type: "datetime2",
                nullable: true);

            // Objave koje su već objavljene prije ove kolone ne smiju dobiti notifikaciju: bez ovoga bi zakazivač
            // Workera pri prvom startu poslao notifikacije za sve stare objave
            migrationBuilder.Sql("UPDATE [News] SET [NotifiedAt] = [PublishedAt] WHERE [PublishedAt] <= SYSUTCDATETIME();");

            migrationBuilder.CreateIndex(
                name: "IX_News_PublishedAt",
                table: "News",
                column: "PublishedAt");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_News_PublishedAt",
                table: "News");

            migrationBuilder.DropColumn(
                name: "NotifiedAt",
                table: "News");
        }
    }
}
