using Torvin.Model.Validation;
using Torvin.Services.Security;

namespace Torvin.Tests;

public class PasswordGeneratorTests
{
    [Fact]
    public void New_AlwaysMeetsPolicy_HasNoLookalikes_AndDoesNotRepeat()
    {
        var passwords = Enumerable.Range(0, 1000).Select(_ => PasswordGenerator.New()).ToList();

        var policy = new StrongPasswordAttribute();
        Assert.All(passwords, password =>
        {
            Assert.Equal(PasswordGenerator.Length, password.Length);
            Assert.True(policy.IsValid(password), password);
            Assert.DoesNotContain(password, c => "0O1lI".Contains(c));
        });
        Assert.Equal(passwords.Count, passwords.Distinct().Count());
    }
}
