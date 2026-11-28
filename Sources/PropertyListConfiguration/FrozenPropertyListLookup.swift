//
//  FrozenPropertyListLookup.swift
//  PropertyListConfiguration
//
//  Created by Valeriy Malishevskyi on 03.10.2026.
//

import Configuration

/// Why a frozen value could not be read.
///
/// Neither case carries the value, only the metatype of what was stored.
public enum FrozenLookupError: Error, Sendable {
    /// The stored value cannot be read as the requested type.
    case typeMismatch(sourceType: Any.Type)
    /// The key's path leads into a cyclic or otherwise unreadable part of the graph.
    case malformedBranch(sourceType: Any.Type)
}

/// Resolves configuration keys against a frozen property-list graph.
///
/// A provider and its snapshots share one lookup, so they decode and classify secrets the same
/// way.
public struct FrozenPropertyListLookup: Sendable {
    private let list: FrozenPropertyList
    private let resolvesFlatKeys: Bool
    private let secretsSpecifier: SecretsSpecifier<String, ConfigContent>

    /// Creates a lookup over `list`.
    ///
    /// - Parameters:
    ///   - list: The frozen graph.
    ///   - secretsSpecifier: Decides which keys are secret. It receives the dot-joined key and
    ///     the decoded content.
    ///   - resolvesFlatKeys: When `true`, `["api", "timeout"]` is read as the literal key
    ///     `"api.timeout"`; otherwise the components are walked through nested dictionaries.
    public init(
        _ list: FrozenPropertyList,
        secretsSpecifier: SecretsSpecifier<String, ConfigContent>,
        resolvesFlatKeys: Bool = false
    ) {
        self.list = list
        self.secretsSpecifier = secretsSpecifier
        self.resolvesFlatKeys = resolvesFlatKeys
    }

    /// Resolves `key` as `type`.
    ///
    /// - Parameter key: The provider's view of the key. Its components select the value, and
    ///   its dot-joined form is what the secrets specifier sees, so a reader prefix is included
    ///   and context is not.
    /// - Returns: A lookup result whose value is `nil` when the key is genuinely absent.
    /// - Throws: ``FrozenLookupError`` when a present value cannot be read as `type`, or when
    ///   the path enters a malformed part of the graph.
    public func value(forKey key: AbsoluteConfigKey, type: ConfigType) throws -> LookupResult {
        let encodedKey = Self.encode(key)
        let value = try resolve(key.components)
        guard let value else {
            return LookupResult(encodedKey: encodedKey, value: nil)
        }
        let content: ConfigContent
        do {
            content = try value.decoded(as: type)
        } catch {
            throw FrozenLookupError.typeMismatch(sourceType: value.sourceType)
        }
        let isSecret = secretsSpecifier.isSecret(key: encodedKey, value: content)
        return LookupResult(encodedKey: encodedKey, value: ConfigValue(content, isSecret: isSecret))
    }

    /// The key's components joined by a dot.
    public static func encode(_ key: AbsoluteConfigKey) -> String {
        key.components.joined(separator: ".")
    }

    /// Walks `components` through the frozen tree.
    private func resolve(_ components: [String]) throws -> PropertyListValue? {
        if resolvesFlatKeys {
            let flat = list.root[components.joined(separator: ".")]
            guard let flat, !flat.isUnreadable else {
                if let flat, flat.isUnreadable {
                    throw FrozenLookupError.malformedBranch(sourceType: flat.sourceType)
                }
                return nil
            }
            return flat
        }

        var current: PropertyListValue = .dictionary(list.root)
        for component in components {
            // Every container on the path must be readable, not just the last one.
            if current.isUnreadable {
                throw FrozenLookupError.malformedBranch(sourceType: current.sourceType)
            }
            guard case .dictionary(let dictionary) = current else {
                throw FrozenLookupError.malformedBranch(sourceType: current.sourceType)
            }
            guard let next = dictionary[component] else { return nil }
            current = next
        }
        if current.isUnreadable {
            throw FrozenLookupError.malformedBranch(sourceType: current.sourceType)
        }
        return current
    }
}