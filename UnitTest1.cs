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
    [Fact]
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

    [Fact]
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
}
