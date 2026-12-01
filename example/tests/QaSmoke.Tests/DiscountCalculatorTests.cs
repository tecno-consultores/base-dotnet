using Xunit;

namespace QaSmoke.Tests;

public class DiscountCalculatorTests
{
    [Theory]
    [InlineData(200, 15, 170)]
    [InlineData(0, 0, 0)]
    [InlineData(100, 100, 0)]
    public void CalculateReturnsExpectedDiscount(int amount, int percent, int expected)
    {
        int result = DiscountCalculator.Calculate(amount, percent);
        Assert.Equal(expected, result);
    }

    [Theory]
    [InlineData(-1, 10)]
    [InlineData(100, -1)]
    [InlineData(100, 101)]
    public void CalculateThrowsOnOutOfRangeInputs(int amount, int percent)
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => DiscountCalculator.Calculate(amount, percent));
    }
}
