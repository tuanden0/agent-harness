using Text;

namespace Auth;

public static class Credentials
{
    public static bool Valid(string user, string password) =>
        Normalizer.Normalize(user) != "" && password != "";
}
