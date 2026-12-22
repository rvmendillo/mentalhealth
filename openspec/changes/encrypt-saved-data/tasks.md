# Tasks

## 1. Kit

- [x] 1.1 Vault format, key wrap and rewrap (Bodice layout), `DataStore` cipher support with legacy plain JSON; verified by unit tests (round trip, migrate, tamper, wrong device key, rewrap)

## 2. App

- [x] 2.1 Secure Enclave device keys, Keychain wrap, lock screen and Settings switch; verified by CI UI tests
- [x] 2.2 Privacy text mentions encryption

## 3. Docs and gate

- [x] 3.1 README and CHANGELOG
- [ ] 3.2 Test gate: `swift test`, content validator, OpenSpec strict validate, `bmad-code-review`, green CI

## Workflow follow-up

- Archive with `openspec-archive-change` after shipping.
