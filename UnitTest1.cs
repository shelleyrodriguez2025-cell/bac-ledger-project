using System.Text.RegularExpressions;
using Xunit;

namespace LedgerIngestion.Tests;

public sealed record FilingPaymentReceived(
    string EventId,
    string FilingId,
    string CustomerId,
    int AmountCents,
    string Currency,
    DateTimeOffset FilingSubmittedAt,
    DateTimeOffset? ServiceCompletedAt
);

public sealed class LedgerProcessor
{
    private readonly HashSet<string> _processedEventIds = new();
    private readonly List<FilingPaymentReceived> _acceptedEvents = new();

    public IReadOnlyList<FilingPaymentReceived> AcceptedEvents => _acceptedEvents;

    public bool TryIngest(FilingPaymentReceived paymentEvent)
    {
        if (string.IsNullOrWhiteSpace(paymentEvent.EventId) ||
            string.IsNullOrWhiteSpace(paymentEvent.FilingId) ||
            string.IsNullOrWhiteSpace(paymentEvent.CustomerId))
        {
            return false;
        }

        if (paymentEvent.AmountCents == 0)
        {
            return false;
        }

        if (!Regex.IsMatch(paymentEvent.Currency ?? string.Empty, "^[A-Z]{3}$"))
        {
            return false;
        }

        if (!_processedEventIds.Add(paymentEvent.EventId))
        {
            // Duplicate eventId: safely ignore for idempotency
            return false;
        }

        _acceptedEvents.Add(paymentEvent);
        return true;
    }
}

public class UnitTest1
{
    /// <summary>
    /// Tests LedgerProcessor.TryIngest idempotency: a duplicate EventId is rejected
    /// and does not append a second entry to AcceptedEvents.
    /// </summary>
    [Fact(DisplayName = "LedgerProcessor.TryIngest ignores duplicate EventId")]
    public void TryIngest_IgnoresDuplicateEventId()
    {
        var processor = new LedgerProcessor();
        var submittedAt = DateTimeOffset.Parse("2026-11-29T12:00:00Z");

        var first = new FilingPaymentReceived(
            EventId: "evt-1001",
            FilingId: "fil-2001",
            CustomerId: "cust-3001",
            AmountCents: 15000,
            Currency: "USD",
            FilingSubmittedAt: submittedAt,
            ServiceCompletedAt: submittedAt
        );

        var duplicate = first with { AmountCents = 99999 };

        Assert.True(processor.TryIngest(first));
        Assert.False(processor.TryIngest(duplicate));
        Assert.Single(processor.AcceptedEvents);
        Assert.Equal(15000, processor.AcceptedEvents[0].AmountCents);
    }

    /// <summary>
    /// Tests LedgerProcessor.TryIngest amount validation: negative amounts (refunds)
    /// are accepted, while zero amounts are rejected.
    /// </summary>
    [Fact(DisplayName = "LedgerProcessor.TryIngest accepts negative refund amounts and rejects zero")]
    public void TryIngest_AcceptsNegativeAmountForRefund_AndRejectsZero()
    {
        var processor = new LedgerProcessor();
        var submittedAt = DateTimeOffset.Parse("2026-11-29T12:00:00Z");

        var refund = new FilingPaymentReceived(
            EventId: "evt-1002",
            FilingId: "fil-2001",
            CustomerId: "cust-3001",
            AmountCents: -5000,
            Currency: "USD",
            FilingSubmittedAt: submittedAt,
            ServiceCompletedAt: null
        );

        var zeroAmount = refund with { EventId = "evt-1003", AmountCents = 0 };

        Assert.True(processor.TryIngest(refund));
        Assert.False(processor.TryIngest(zeroAmount));
        Assert.Single(processor.AcceptedEvents);
    }

    /// <summary>
    /// Tests LedgerProcessor.TryIngest across sample dataset scenarios: duplicate EventId,
    /// negative refund, zero amount, and lowercase currency code.
    /// </summary>
    [Theory(DisplayName = "LedgerProcessor.TryIngest evaluates payment and refund test cases")]
    [MemberData(nameof(IngestionTestCases))]
    public void TryIngest_EvaluatesDatasetCases(
        FilingPaymentReceived paymentEvent,
        bool expectedAccepted,
        int expectedAcceptedCount)
    {
        var processor = new LedgerProcessor();
        var submittedAt = DateTimeOffset.Parse("2026-11-29T12:00:00Z");
        var seed = new FilingPaymentReceived(
            EventId: "evt-1001",
            FilingId: "fil-2001",
            CustomerId: "cust-3001",
            AmountCents: 15000,
            Currency: "USD",
            FilingSubmittedAt: submittedAt,
            ServiceCompletedAt: submittedAt
        );

        processor.TryIngest(seed);
        var result = processor.TryIngest(paymentEvent);

        Assert.Equal(expectedAccepted, result);
        Assert.Equal(expectedAcceptedCount, processor.AcceptedEvents.Count);
    }

    public static IEnumerable<object[]> IngestionTestCases()
    {
        var t = DateTimeOffset.Parse("2026-11-29T12:00:00Z");

        // Duplicate EventId is rejected; count stays 1
        yield return new object[]
        {
            new FilingPaymentReceived("evt-1001", "fil-2001", "cust-3001", 99999, "USD", t, t),
            false,
            1
        };

        // Negative refund is accepted; count becomes 2
        yield return new object[]
        {
            new FilingPaymentReceived("evt-1002", "fil-2001", "cust-3001", -5000, "USD", t, null),
            true,
            2
        };

        // Zero amount is rejected; count stays 1
        yield return new object[]
        {
            new FilingPaymentReceived("evt-1004", "fil-2003", "cust-3003", 0, "USD", t, null),
            false,
            1
        };

        // Lowercase currency is rejected; count stays 1
        yield return new object[]
        {
            new FilingPaymentReceived("evt-1005", "fil-2004", "cust-3004", 12000, "usd", t, t),
            false,
            1
        };
    }
}
