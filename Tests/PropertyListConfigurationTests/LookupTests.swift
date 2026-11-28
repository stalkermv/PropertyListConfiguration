//
//  LookupTests.swift
//  PropertyListConfigurationTests
//
//  Created by Valeriy Malishevskyi on 28.11.2026.
//

import Configuration
import Foundation
import Testing
@testable import PropertyListConfiguration

@Suite("Frozen Property List Lookup")
struct LookupTests {
    private func lookup(
        _ values: [String: Any],
        flat: Bool = false,
        secrets: SecretsSpecifier<String, ConfigContent> = .none
    ) -> FrozenPropertyListLookup {
        FrozenPropertyListLookup(FrozenPropertyList(values: values), secretsSpecifier: secrets, resolvesFlatKeys: flat)
    }

    private func read(
        _ values: [String: Any], _ key: [String], _ type: ConfigType, flat: Bool = false
    ) throws -> ConfigContent? {
        try lookup(values, flat: flat).value(forKey: AbsoluteConfigKey(key), type: type).value?.content
    }

    @Test("Nested lookup walks dictionaries, flat lookup reads the dot-joined key")
    func nestedAndFlatKeys() throws {
        let values: [String: Any] = ["api": ["timeout": 30], "api.timeout": 60]
        #expect(try read(values, ["api", "timeout"], .int) == .int(30))
        #expect(try read(values, ["api", "timeout"], .int, flat: true) == .int(60))
        #expect(FrozenPropertyListLookup.encode(AbsoluteConfigKey(["api", "timeout"])) == "api.timeout")
    }

    @Test("A missing key reports no value")
    func missingKey() throws {
        #expect(try read([:], ["missing"], .string) == nil)
        #expect(try read(["a": ["b": 1]], ["a", "missing"], .int) == nil)
    }

    @Test("A wrong-typed value is a type mismatch carrying only the metatype")
    func typeMismatch() {
        #expect {
            try read(["port": "secret-text"], ["port"], .int)
        } throws: { error in
            guard case .typeMismatch(let sourceType) = error as? FrozenLookupError else { return false }
            return sourceType == String.self && !String(describing: error).contains("secret-text")
        }
    }

    @Test("Walking into a cyclic or non-dictionary branch is malformed, not missing")
    func malformedBranch() throws {
        let cyclic = NSMutableDictionary()
        cyclic["name"] = "root"
        cyclic["self"] = cyclic
        let values = cyclic as! [String: Any]

        #expect(try read(values, ["name"], .string) == .string("root"))
        #expect {
            try read(values, ["self", "self", "name"], .string)
        } throws: { error in
            if case .malformedBranch = error as? FrozenLookupError { return true }
            return false
        }
        #expect {
            try read(["leaf": "text"], ["leaf", "child"], .string)
        } throws: { error in
            if case .malformedBranch = error as? FrozenLookupError { return true }
            return false
        }
    }

    @Test("An unsupported value fails on lookup with its metatype")
    func unsupportedValue() {
        #expect {
            try read(["bad": NSObject()], ["bad"], .string)
        } throws: { error in
            guard case .malformedBranch(let sourceType) = error as? FrozenLookupError else { return false }
            return sourceType == NSObject.self
        }
    }

    @Test("The secrets specifier sees the dot-joined key and the decoded content")
    func secretsSpecifier() throws {
        let specifier = SecretsSpecifier<String, ConfigContent>.dynamic { key, content in
            key == "api.token" && content == .string("abc")
        }
        let lookup = lookup(["api": ["token": "abc", "name": "public"]], secrets: specifier)

        let token = try lookup.value(forKey: AbsoluteConfigKey(["api", "token"]), type: .string)
        let name = try lookup.value(forKey: AbsoluteConfigKey(["api", "name"]), type: .string)
        #expect(token.value?.isSecret == true)
        #expect(name.value?.isSecret == false)
        #expect(token.encodedKey == "api.token")
    }
}
