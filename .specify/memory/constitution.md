# Account Insights Constitution

## Core Principles

### I. Layered Apex Architecture

Apex code MUST follow a Controller → Service → Selector layering, with a DTO as the UI contract.

- Controllers (`*Controller`) MUST only expose `@AuraEnabled` entry points, delegate to a Service
  and translate exceptions into `AuraHandledException`. They MUST NOT contain business logic or
  SOQL.
- Services (`*Service`) MUST hold all business logic and calculations. They MUST NOT contain
  inline SOQL; all reads go through a Selector.
- Selectors (`*Selector`) MUST be the only place where SOQL is written. Each method answers one
  question and returns a non-null value (`0`, an empty collection, or a pre-filled map).
- Data returned to LWC MUST be shaped by a DTO with `@AuraEnabled` properties; LWC MUST NOT depend
  on raw SObject shapes for computed results.

Rationale: a single place per concern keeps queries reviewable for security and governor limits,
and lets scoring logic change without touching the UI contract.

### II. Secure by Default

- Every Apex class MUST be declared `with sharing` unless a documented exception is approved in
  review.
- Every SOQL query MUST use `WITH USER_MODE` so that object and field-level security is enforced
  (required by PMD `ApexCRUDViolation`).
- Errors surfaced to the UI MUST go through `AuraHandledException`; stack traces and internal
  details MUST NOT be exposed to users.
- Secrets, org credentials and local org config (`.sf/`, `.sfdx/`) MUST NOT be committed.

Rationale: the component runs on record pages for many users; data visibility must match each
user's permissions without extra code.

### III. Transparent, Deterministic Scoring

The Account Health Score MUST be explainable from what the UI shows.

- Every factor MUST produce a score in the range 0–100, a weight, a human-readable `label` and a
  `displayValue` that shows the raw input behind the score.
- Factor weights MUST be percentages that sum to exactly 100; the overall score is
  `Σ (weight / 100 × score)`.
- Scoring thresholds and penalties MUST be named `private static final` constants with ApexDoc;
  magic numbers in formulas are not allowed.
- "Last 12 months" MUST be expressed as `LAST_N_DAYS:365` (not `LAST_N_YEARS:1`).
- Missing data MUST map to an explicit, documented score (for example, no closed opportunities
  → neutral 50, no activity → 0) and a `displayValue` that says so; it MUST NOT throw or return
  null.
- Unknown factor keys MUST fail loudly (`IllegalArgumentException`), never be silently ignored.
- Status bands in the UI (Healthy ≥ 70, Needs Attention ≥ 40, At Risk < 40) MUST be defined as
  named constants in one place.

Rationale: users act on the score; a number they cannot trace to its inputs erodes trust.

### IV. Verified Before Merge

- New or changed Apex MUST ship with Apex test classes that cover the success path, empty-data
  path and error path, with at least 75% org-wide coverage and assertions on scores, not only on
  execution.
- New or changed LWC behaviour MUST have Jest tests for each UI state (loading, error, empty,
  data); placeholder tests (`expect(1).toBe(1)`) MUST be replaced when the component is touched.
- Apex MUST pass a dry-run deploy (`sf project deploy start --dry-run`) before commit, because the
  pre-commit Prettier step fails on Apex syntax errors.
- Apex MUST pass Code Analyzer with the PMD Security, Performance and ErrorProne rule sets with no
  new violations.

Rationale: the org is the only runtime; catching errors locally is far cheaper than in a deployed
org.

### V. Documented Simplicity

- Every Apex class and member (public or private) MUST carry ApexDoc (`@description`, plus
  `@param` / `@return` where applicable).
- All code, comments and UI text MUST be written in English.
- Build only what the current feature needs (YAGNI). Planned features in the LWC are kept as plain
  `<p>` placeholders; a feature replaces only its own placeholder.
- Empty blocks (empty constructors, empty `when else`) MUST NOT be added (PMD
  `EmptyStatementBlock`).
- Added complexity (new layers, frameworks, triggers, async jobs) MUST be justified in the
  feature plan.

Rationale: this is a learning lab project; readable, minimal code is the product as much as the
feature is.

## Platform & Technology Constraints

- Platform: Salesforce DX project, source format, `sourceApiVersion` 68.0, no namespace, single
  package directory `force-app/main/default/`.
- Backend: Apex only. UI: Lightning Web Components with SLDS and base `lightning-*` components;
  no third-party UI libraries without an amendment.
- Data access respects governor limits: aggregate queries (`SUM`, `COUNT`, `GROUP BY`) are
  preferred over loading records; no SOQL or DML inside loops.
- LWC reads data through `@wire` with `cacheable=true` Apex where possible; UI getters use
  optional chaining (`this.health?.`) because the wire value is undefined in Jest.
- Formatting is owned by Prettier (with `prettier-plugin-apex` and `@prettier/plugin-xml`); LWC
  HTML is excluded and kept unwrapped. LWC JavaScript is linted with ESLint (`eslint.config.js`).
- Demo data is created and removed only through `scripts/apex/seed-demo-data.apex` and
  `scripts/apex/cleanup-demo-data.apex`.

## Development Workflow & Quality Gates

- Work happens on a feature branch (`feat/…`, `fix/…`, `chore/…`); pull requests target `master`.
  Direct commits to `master` are not allowed.
- Commit messages use a type prefix (`feat:`, `fix:`, `chore:`, `docs:`, `add:`) and describe one
  logical change.
- The pre-commit hook (husky + lint-staged) MUST pass: Prettier, ESLint on LWC JavaScript, and
  related Jest tests. Hooks MUST NOT be skipped (`--no-verify`).
- Before opening a PR the author MUST have: a passing dry-run deploy, passing Jest tests, no new
  Code Analyzer violations, and, for scoring changes, a manual check via anonymous Apex or the
  record page with seeded demo data.
- Spec Kit features (`/speckit-specify` → `/speckit-plan` → `/speckit-tasks` →
  `/speckit-implement`) MUST pass the Constitution Check in the plan before implementation.

## Governance

- This constitution supersedes other practices in this repository. Where `CLAUDE.md` or other
  guidance conflicts with it, the constitution wins until it is amended.
- Amendments are made through a pull request that edits this file, states the reason, bumps the
  version and updates the Last Amended date. Changes that affect existing code include a migration
  note or follow-up tasks.
- Versioning follows semantic versioning: MAJOR for removing or redefining a principle, MINOR for
  a new principle or section or materially expanded guidance, PATCH for clarifications and
  wording.
- Every PR review and every Spec Kit plan MUST check compliance with the Core Principles. Any
  deviation MUST be recorded with its justification in the plan's Complexity Tracking section.
- Runtime development guidance (commands, architecture notes) lives in `CLAUDE.md`.

**Version**: 1.0.0 | **Ratified**: 2026-12-19 | **Last Amended**: 2026-12-19
