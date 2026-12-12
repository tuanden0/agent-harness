namespace Auth.Tests;

public class CredentialsTests
{
    [Theory]
    [InlineData("alice", "pw", true)]
    [InlineData("  ", "pw", false)]
    [InlineData("alice", "", false)]
    public void Valid(string user, string password, bool want) =>
        Assert.Equal(want, Credentials.Valid(user, password));
}
