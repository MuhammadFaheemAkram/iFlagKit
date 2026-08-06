# Security Policy

## Supported Versions

FlagKit is a learning/showcase SDK. Security fixes are applied to the `main` branch.

| Version | Supported |
|---------|-----------|
| main    | ✅        |

## Reporting a Vulnerability

Please **do not** open a public issue for security-sensitive reports. Instead, contact the
maintainers privately (e.g. via a direct message or the repository's private security advisory
feature) with:

- a description of the issue and its impact,
- steps to reproduce,
- affected versions/commit.

You can expect an initial response within a few days. Once a fix is available it will be released
on `main` and noted in [CHANGELOG.md](CHANGELOG.md).

## Scope & notes

- FlagKit ships a **fake** remote config service (bundled JSON) — there is no real network
  endpoint or authentication in this project.
- The SDK stores flags in its own on-device SwiftData container and a `UserDefaults` timestamp;
  it does not transmit user data anywhere.
- Flag values and targeting rules should be treated as **non-secret configuration**. Do not use
  feature flags to store secrets.
