/**
 * @description Selector encapsulating SOQL queries for Account Insights.
 */
public with sharing class AccountInsightsSelector {
    /**
     * @description Default constructor.
     */
    public AccountInsightsSelector() {
    }

    public static Decimal getAmountPerYear(Id accountId) {
        AggregateResult ar = [
            SELECT SUM(Amount) total
            FROM Opportunity
            WHERE
                CloseDate >= LAST_N_YEARS:1
                AND IsWon = TRUE
                AND AccountId = :accountId
            WITH USER_MODE
        ];
        return (Decimal) ar.get('total');
    }

    /**
     * @description Returns the date of the most recent activity of the given Account,
     * considering closed Tasks, past Events and EmailMessages related to the Account.
     * Account.LastActivityDate is not used because it does not include EmailMessages.
     * @param accountId Id of the Account.
     * @return Date of the latest activity, or null when there is no activity at all.
     */
    public static Date getLastActivityDate(Id accountId) {
        Datetime now = Datetime.now();
        List<Task> tasks = [
            SELECT ActivityDate
            FROM Task
            WHERE
                AccountId = :accountId
                AND IsClosed = TRUE
                AND ActivityDate <= TODAY
            WITH USER_MODE
            ORDER BY ActivityDate DESC NULLS LAST
            LIMIT 1
        ];
        List<Event> events = [
            SELECT ActivityDateTime
            FROM Event
            WHERE AccountId = :accountId AND ActivityDateTime <= :now
            WITH USER_MODE
            ORDER BY ActivityDateTime DESC NULLS LAST
            LIMIT 1
        ];
        List<EmailMessage> emails = [
            SELECT MessageDate
            FROM EmailMessage
            WHERE RelatedToId = :accountId
            WITH USER_MODE
            ORDER BY MessageDate DESC NULLS LAST
            LIMIT 1
        ];

        Date latest = tasks.isEmpty() ? null : tasks[0].ActivityDate;
        Datetime eventDate = events.isEmpty()
            ? null
            : events[0].ActivityDateTime;
        Datetime emailDate = emails.isEmpty() ? null : emails[0].MessageDate;
        if (
            eventDate != null && (latest == null || eventDate.date() > latest)
        ) {
            latest = eventDate.date();
        }
        if (
            emailDate != null && (latest == null || emailDate.date() > latest)
        ) {
            latest = emailDate.date();
        }
        return latest;
    }
}
