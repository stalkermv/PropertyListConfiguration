# PropertyListConfiguration

Shared property-list support for the
[swift-configuration](https://github.com/apple/swift-configuration) providers `InfoPlistProvider`
and `XcodeConfigProvider`.

It copies a property-list graph (`[String: Any]` or `NSDictionary`) into Swift value types once,
and resolves configuration keys against that copy. Most apps use one of the providers instead of
this package directly.

## Requirements

- Swift 6.2+
- iOS 18 / macOS 15 / tvOS 18 / watchOS 11 / visionOS 2
- [swift-configuration](https://github.com/apple/swift-configuration) 1.2.1+

## Usage

```swift
import Configuration
import PropertyListConfiguration

let list = FrozenPropertyList(values: ["api": ["timeout": 30]])
let lookup = FrozenPropertyListLookup(list, secretsSpecifier: .none)

let result = try lookup.value(forKey: AbsoluteConfigKey(["api", "timeout"]), type: .int)
// result.value?.content == .int(30)
```

- Later changes to the source dictionary are not observed.
- Numbers convert only when the conversion is exact; a value above `Int.max` is refused for
  `Int` instead of wrapping. Bytes come from `Data`.
- A cyclic or unsupported part of the graph throws `FrozenLookupError.malformedBranch` on lookup
  instead of looking like a missing key. Errors carry the stored value's type, never the value.
- With `resolvesFlatKeys: true`, `["api", "timeout"]` is read as the literal key `"api.timeout"`.

## License

MIT. See [LICENSE](LICENSE).
