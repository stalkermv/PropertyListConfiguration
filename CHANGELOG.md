# Changelog

All notable changes to this project are documented in this file.

## Unreleased

First release, split out of SwiftUIConfiguration.

### Added

- `FrozenPropertyList`, which copies a property-list graph into Swift value types.
- `FrozenPropertyListLookup`, which resolves nested or flat keys, decodes all ten
  configuration types exactly, and applies a `SecretsSpecifier`.
- `FrozenLookupError` for type mismatches and malformed branches.
