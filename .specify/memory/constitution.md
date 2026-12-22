# mentalhealth Constitution

## Core Principles

### I. Spec before code
Every change starts as a BMAD story, then an OpenSpec change checked against this constitution. Larger features also get a Spec Kit feature folder (`specs/<n>-<name>/`).

### II. Tests gate every change
A change ships only when the project's tests pass. New behaviour comes with tests.
Test command: `swift test` in `Packages/RenewedMindKit` and `python3 Tools/validate_content.py` locally; the iOS 26 and iOS 18 UI-test jobs in `.github/workflows/ios.yml` in CI. Every new engine function has unit tests; every new screen has a UI test.

### III. Privacy
User data stays on the device unless the user chooses to share it. No personal details in logs, commits or third-party requests. Secrets never enter the repository or CI logs.

### IV. Code review
Code review uses BMAD only (`bmad-code-review`).

### V. Project principles
- Scripture is quoted verbatim from the Berean Standard Bible and checked by `Tools/validate_content.py`.
- The on-device crisis screen runs before any AI; crisis language is never sent to an AI model.
- Health claims cite peer-reviewed research with verified DOIs, and limits are stated plainly.
- The app's own wording names "Almighty God", "Christ", or "Jesus" rather than a bare "God" or "Lord".
- iOS 17 is the minimum; FoundationModels stays weak-linked.

## Governance
This constitution overrides other practice. Amendments need a version bump and a note in the change that made them.

**Version**: 0.2.0 | **Ratified**: 2026-12-22 | **Last Amended**: 2026-12-22

Amendment 0.2.0: filled in the test command (II) and the project principles (V), made with the Daylio import change.
