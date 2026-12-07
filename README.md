# Journal de chantier

SwiftUI starter for a construction-site daily journal. It currently includes a journal list, a report form, an in-memory store, a unit test, and a UI smoke test. The submitted assignment and conception were not present in the repository, so the domain and screens are deliberately small until those materials are added.

## CI feedback loop

`iOS CI` is reusable (`workflow_call`) and manually dispatchable. It runs one standard `macos-15` job that builds and executes the unit and UI tests together; a screenshot artifact is exported only on requested runs. Screenshot artifacts contain only PNGs and expire after one day.

The budget guard totals the completed monthly `iOS build, tests & optional screenshots` jobs through the GitHub API, rounds each up to a minute, reserves the next job's 18-minute cap, and declines the job if that would exceed 290 minutes. Jobs are serialized to avoid a race. Keep other macOS Actions workflows out of this repository or include them in the same accounting rule.

Dispatch, monitor, print compiler/test failures, and download the PNGs with:

```bash
chmod +x .github/scripts/dispatch-ios-ci.sh
.github/scripts/dispatch-ios-ci.sh Youssef-Hamdani/Projet_Mobile
```

Use `SCREENSHOTS=false` for ordinary validation runs; this avoids attachment export and artifact storage.
