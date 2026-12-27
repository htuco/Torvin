using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Torvin.Services.Migrations
{
    /// <inheritdoc />
    public partial class AddUserPhotoKey : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "PhotoKey",
                table: "Users",
                type: "varchar(32)",
                unicode: false,
                maxLength: 32,
                nullable: true);

            // Slike koje već postoje dobiju ključ, da se vide i poslije nadogradnje
            migrationBuilder.Sql("""
                UPDATE Users SET PhotoKey = LOWER(CONVERT(varchar(32), CRYPT_GEN_RANDOM(16), 2))
                WHERE ProfileImage IS NOT NULL
                """);

            migrationBuilder.CreateIndex(
                name: "IX_Users_PhotoKey",
                table: "Users",
                column: "PhotoKey",
                unique: true,
                filter: "[PhotoKey] IS NOT NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_Users_PhotoKey",
                table: "Users");

            migrationBuilder.DropColumn(
                name: "PhotoKey",
                table: "Users");
        }
    }
}
