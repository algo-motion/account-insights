/**
 * @description Service containing the business logic for calculating Account health scores.
 */
public with sharing class AccountInsightsService {
    /**
     * @description Yearly won revenue that earns the maximum Revenue score of 100.
     */
    private static final Decimal REVENUE_TARGET = 100000;
    /**
     * @description Points deducted from the Open Cases score for each open Case.
     */
    private static final Decimal OPEN_CASE_PENALTY = 10;
    /**
     * @description Points deducted from the Last Activity score for each day without activity.
     */
    private static final Decimal DAYS_INACTIVE_PENALTY = 2;
    /**
     * @description Calculates the health score of the given Account.
     * @param accountId Id of the Account to evaluate.
     * @return AccountInsightsDTO containing the score and its contributing factors.
     */
    public static AccountInsightsDTO getHealthScore(Id accountId) {
        AccountInsightsDTO dto = new AccountInsightsDTO();
        // Revenue
        Decimal revenue12m = AccountInsightsSelector.getAmountPerYear(
            accountId
        );
        addFactor(
            dto,
            new Map<String, Decimal>{ 'revenue' => revenue12m },
            'revenue'
        );
        // Open Cases
        Map<String, Decimal> openCaseCounts = AccountInsightsSelector.getOpenCaseCountsByPriority(
            accountId
        );
        addFactor(dto, openCaseCounts, 'openCases');
        // Last Activity
        Date lastActivityDate = AccountInsightsSelector.getLastActivityDate(
            accountId
        );
        Map<String, Decimal> lastActivityDays = new Map<String, Decimal>{
            'lastActivity' => lastActivityDate == null
                ? null
                : lastActivityDate.daysBetween(Date.today())
        };
        addFactor(dto, lastActivityDays, 'lastActivity');
        // Win Rate
        addFactor(
            dto,
            AccountInsightsSelector.getClosedOpportunityCounts(accountId),
            'winRate'
        );
        // Recalculate score
        dto.calcScore();
        return dto;
    }

    /**
     * @description Scores one factor from its input values and adds it to the DTO.
     * @param dto DTO to add the factor to.
     * @param values Input values for the factor (e.g. 'revenue' => amount, or Priority => open Case count).
     * @param key Key of the factor to add ('revenue', 'openCases', 'lastActivity' or 'winRate').
     */
    private static void addFactor(
        AccountInsightsDTO dto,
        Map<String, Decimal> values,
        String key
    ) {
        switch on key {
            when 'revenue' {
                String displayValue =
                    '$' +
                    values.get('revenue').format() +
                    ' / Year';
                Decimal score = Math.min(
                    100,
                    values.get('revenue') / REVENUE_TARGET * 100
                );
                dto.addFactor(
                    key, // key
                    'Revenue', // label
                    score, // score
                    20, // weight
                    displayValue // displayValue
                );
            }
            when 'openCases' {
                Decimal openCaseNum = 0;
                Decimal highCaseNum = 0;
                for (Decimal val : values.values()) {
                    openCaseNum += val;
                }
                Decimal score = Math.max(
                    0,
                    100 - OPEN_CASE_PENALTY * openCaseNum
                );
                highCaseNum = values.containsKey('High')
                    ? values.get('High')
                    : 0;
                dto.addFactor(
                    key, // key
                    'Open Cases', // label
                    score, // score
                    30, // weight
                    openCaseNum +
                        ' case (' +
                        highCaseNum +
                        ' High)' // displayValue
                );
            }
            when 'lastActivity' {
                Decimal lastActivityDays = (Decimal) values.get('lastActivity');
                Decimal score = (lastActivityDays == null ||
                    lastActivityDays < 0)
                    ? 0
                    : Math.max(
                          0,
                          100 - DAYS_INACTIVE_PENALTY * lastActivityDays
                      );
                dto.addFactor(
                    key, // key
                    'Last Activity', // label
                    score, // score
                    20, // weight
                    lastActivityDays == null
                        ? 'No Activity'
                        : lastActivityDays + ' days ago' // displayValue
                );
            }
            when 'winRate' {
                Decimal won = values.get('won');
                Decimal closed = won + values.get('lost');
                Decimal score = closed == 0
                    ? 50
                    : (won / closed * 100).setScale(0);
                String displayValue = closed == 0
                    ? 'No closed opportunities'
                    : won + ' of ' + closed + ' won';
                dto.addFactor(
                    key, // key
                    'Win Rate', // label
                    score, // score
                    30, // weight
                    displayValue // displayValue
                );
            }
            when else {
                throw new IllegalArgumentException(
                    'Unknown factor key: ' + key
                );
            }
        }
    }
}
