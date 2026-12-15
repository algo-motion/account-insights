# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Salesforce DX project (API 68.0, no namespace) for **Account Insights**: an LWC on the Account record page backed by Apex that computes an Account Health Score. Source lives under `force-app/main/default/`. The user communicates in Vietnamese; all code, comments and UI text are in English.

## Commands

```bash
# Deploy (default org alias `lab-org`, set locally in the git-ignored .sf/config.json)
sf project deploy start --metadata ApexClass
sf project deploy start --metadata LightningComponentBundle:accountInsights
sf project deploy start --dry-run --metadata ApexClass      # compile check without changing the org

# LWC lint + Jest
npm run lint
npm test
npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights   # single component/test file

# Formatting
npx prettier --check force-app/main/default/classes/<File>.cls

# Static analysis (PMD rules on Apex; rule-selector has no spaces)
sf code-analyzer run --target force-app/main/default/classes --rule-selector "pmd:(Security,Performance,ErrorProne)"

# Run anonymous Apex / debug logs
sf apex run --file <file.apex>
sf apex tail log --debug-level SFDC_DevConsole

# Demo data (~200 Accounts tagged AccountNumber 'DEMO-xxxx' with Contacts/Opps/Cases/Tasks/Events)
npm run data:seed
npm run data:clean
```

There are no Apex test classes yet; Apex is verified by dry-run deploy plus anonymous Apex that calls `AccountInsightsService.getHealthScore(accountId)` and prints the factors.

## Architecture

Layered Apex, with SOQL only in the Selector:

- `AccountInsightsController.getHealthScore(Id)` is `@AuraEnabled(cacheable=true)`. It delegates to the Service and wraps any exception in `AuraHandledException`.
- `AccountInsightsService.getHealthScore` calls the Selector once per factor and passes each result as a `Map<String, Decimal>` to the private `addFactor(dto, values, key)`. `addFactor` is a `switch on key` (`revenue`, `openCases`, `lastActivity`, `winRate`; `when else` throws). Each branch computes a 0–100 score, a weight, and a `displayValue` string. Scoring constants (`REVENUE_TARGET`, `OPEN_CASE_PENALTY`, `DAYS_INACTIVE_PENALTY`) are `private static final` at the top of the class. Finally it calls `dto.calcScore()`.
- `AccountInsightsSelector` holds static query methods. All of them use `WITH USER_MODE` (required by PMD `ApexCRUDViolation`), use `LAST_N_DAYS:365` for "last 12 months" (not `LAST_N_YEARS:1`, which is about 2 years with `>=`), and return non-null values (0 or empty/pre-filled maps). `Task.ActivityDate` does not support `MAX()`; use `Account.LastActivityDate`.
- `AccountInsightsDTO` holds `@AuraEnabled` `score`, `calculatedAt`, `factors` (inner class `Factor`: key, label, score, weight, displayValue). Weights are percentages that should sum to 100; `calcScore()` sums `weight / 100 * score`.

LWC `accountInsights`:

- `@wire(getHealthScore, { accountId: '$recordId' }) health`. All UI state is derived through getters (`isLoading`, `hasError`, `isEmpty`, `hasData`, `statusLabel`, `ringVariant`, `factors`, ...) using `this.health?.` optional chaining, because the wire value is undefined in Jest.
- Thresholds: `HEALTHY_THRESHOLD = 70` and `AT_RISK_THRESHOLD = 40`. The helptext shows `${label} ${weight}%`, so weights must stay as percentages.
- The HTML contains the Health Score section plus plain-text `<p>` placeholders for planned features (cold account alert, timeline, Sales/Customer Service/Utilities cards). Replace only the placeholder you are implementing.
- `handleRetry` is still a TODO (intended: `refreshApex(this.health)`).

## Conventions and tooling

- Prettier: `tabWidth: 4`, double quotes in JS, `prettier-plugin-apex`. **LWC HTML is excluded** via `.prettierignore` (`**/lwc/**/*.html`) and is kept unwrapped.
- Pre-commit (husky + lint-staged) runs `prettier --write`, `eslint` on LWC JS, and `sfdx-lwc-jest --findRelatedTests`. Prettier fails on Apex syntax errors, so run a dry-run deploy before committing Apex.
- Every public or private Apex member gets ApexDoc (`@description`, `@param`, `@return`).
- PMD flags empty blocks (`EmptyStatementBlock`): don't add empty constructors or empty `when else` branches.
- `code-analyzer.yml`: the flow engine is disabled (it needs Python 3.10+); ESLint uses `eslint.config.js`.
- GitHub: `.github/workflows/claude.yml` responds to `@claude` mentions; `claude-code-review.yml` reviews every PR push (skipped for `claude[bot]`). PRs target `master`.
