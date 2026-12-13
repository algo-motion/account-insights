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
        AggregateResult taskResult = [
            SELECT MAX(ActivityDate) lastDate
            FROM Task
            WHERE AccountId = :accountId AND IsClosed = TRUE
        ];
        AggregateResult eventResult = [
            SELECT MAX(ActivityDateTime) lastDate
            FROM Event
            WHERE AccountId = :accountId AND ActivityDateTime <= :now
        ];
        AggregateResult emailResult = [
            SELECT MAX(MessageDate) lastDate
            FROM EmailMessage
            WHERE RelatedToId = :accountId
        ];

        Date latest = (Date) taskResult.get('lastDate');
        Datetime eventDate = (Datetime) eventResult.get('lastDate');
        Datetime emailDate = (Datetime) emailResult.get('lastDate');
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
