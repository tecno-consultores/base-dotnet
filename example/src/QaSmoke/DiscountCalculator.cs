namespace QaSmoke;

public static class DiscountCalculator
{
    public static int Calculate(int amount, int percent)
    {
        if (amount < 0 || percent < 0 || percent > 100)
        {
            throw new ArgumentOutOfRangeException(nameof(amount), "Amount must be >= 0 and percent in 0..100.");
        }

        return amount - (amount * percent / 100);
    }
}
