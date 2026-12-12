namespace Billing;

public static class Invoice
{
    public static int Total(IEnumerable<int> cents) => cents.Sum();
}
