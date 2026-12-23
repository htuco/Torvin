using Torvin.Model.Constants;
using Torvin.Model.Requests;
using Torvin.Services.Services;
using static Torvin.Tests.AuthFlowTestHelpers;

namespace Torvin.Tests;

public class ResendVerificationTests
{
    [Theory]
    [InlineData("nema@torvin.local", true, false)] // nepostojeći email
    [InlineData("amina@torvin.local", false, false)] // blokiran račun
    [InlineData("amina@torvin.local", true, true)] // email već potvrđen
    public async Task Resend_ForAccountWithNothingToConfirm_SendsNothingAndDoesNotThrow(
        string email, bool isActive, bool emailConfirmed)
    {
        await using var context = await NewContextAsync(TestDatabase.CreateOptions());
        await TestUsers.AddAsync(context, "amina", AppRoles.User, isActive: isActive, emailConfirmed: emailConfirmed);
        var publisher = new FakeMessagePublisher();

        await AuthServiceTests.NewService(context, publisher).ResendVerificationAsync(Request(email));

        Assert.Empty(publisher.Published);
    }

    [Fact]
    public async Task Resend_TwiceWithinPause_SendsOneEmail_AndItsCodeConfirmsAccount()
    {
        await using var context = await NewContextAsync(TestDatabase.CreateOptions());
        var user = await TestUsers.AddAsync(context, "amina", AppRoles.User, emailConfirmed: false);
        var publisher = new FakeMessagePublisher();
        var service = AuthServiceTests.NewService(context, publisher);

        await service.ResendVerificationAsync(Request("amina@torvin.local"));
        await service.ResendVerificationAsync(Request("AMINA@torvin.local"));

        Assert.Single(publisher.Published);
        await service.VerifyEmailAsync(new VerifyEmailRequest { Email = user.Email, Code = LastCode(publisher) });
        Assert.True(user.EmailConfirmed);
    }

    private static ResendVerificationRequest Request(string email) => new() { Email = email };
}
