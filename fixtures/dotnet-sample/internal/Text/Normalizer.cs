namespace Text;

public static class Normalizer
{
    public static string Normalize(string s) => s.Trim().ToLowerInvariant();
}
