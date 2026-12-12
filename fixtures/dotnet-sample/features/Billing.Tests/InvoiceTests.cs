namespace Billing.Tests;

public class InvoiceTests
{
    [Fact]
    public void Total()
    {
        Assert.Equal(350, Invoice.Total([100, 250]));
        Assert.Equal(0, Invoice.Total([]));
    }
}
