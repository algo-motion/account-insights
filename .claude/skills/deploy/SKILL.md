---
name: deploy
description: Validate with a dry-run deploy, then deploy force-app to the default org only if validation passes. Use when the user asks to deploy.
disable-model-invocation: true
---

1. Run `npm run deploy:check`.
2. If it fails: show the Component Failures table (file, line, problem), explain each error in Vietnamese
   with the fix, and STOP. Do not deploy, and do not edit code unless the user asks.
   Ignore "Dependent class is invalid" rows, which are side effects of another class failing.
3. If it passes: run `sf project deploy start --source-dir force-app` and report which components changed.
