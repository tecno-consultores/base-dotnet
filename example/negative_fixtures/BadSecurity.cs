using System.Security.Cryptography;

namespace QaSmoke.Negative;

public static class BadSecurity
{
    // Intentionally invokes weak SHA-1 (CA5350) to prove SDK Roslyn security analyzers block the build.
    public static byte[] WeakHash(byte[] payload)
    {
        using var sha1 = SHA1.Create();
        return sha1.ComputeHash(payload);
    }
}
