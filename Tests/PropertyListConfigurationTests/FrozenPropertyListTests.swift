//
//  FrozenPropertyListTests.swift
//  PropertyListConfigurationTests
//
//  Created by Valeriy Malishevskyi on 03.10.2026.
//

import Foundation
import Testing
@testable import PropertyListConfiguration

@Suite("Frozen Property List Tests")
struct FrozenPropertyListTests {
    @Test("Values freeze into native Swift types")
    func freezesNativeTypes() {
        let frozen = FrozenPropertyList(values: [
            "string": "hello",
            "int": 42,
            "double": 1.5,
            "bool": true,
            "bytes": Data([0x01, 0x02]),
            "array": ["a", "b"],
            "nested": ["inner": "value"],
        ])

        #expect(frozen.root["string"] == .string("hello"))
        #expect(frozen.root["int"] == .int(42))
        #expect(frozen.root["double"] == .double(1.5))
        #expect(frozen.root["bool"] == .bool(true))
        #expect(frozen.root["bytes"] == .data(Data([0x01, 0x02])))
        #expect(frozen.root["array"] == .array([.string("a"), .string("b")]))
        #expect(frozen.root["nested"] == .dictionary(["inner": .string("value")]))
    }

    @Test("A plist Boolean is classified as Bool, not as the number 1")
    func classifiesBooleanBeforeNumber() {
        let frozen = FrozenPropertyList(values: ["flag": true, "count": 1])

        #expect(frozen.root["flag"] == .bool(true))
        #expect(frozen.root["count"] == .int(1))
    }

    @Test("Mutating the source after freezing cannot change the frozen tree")
    func freezesAgainstLaterMutation() {
        let source = NSMutableDictionary()
        source["value"] = "before"
        let nested = NSMutableArray()
        nested.add("first")
        source["list"] = nested

        let frozen = FrozenPropertyList(values: source as! [String: Any])

        source["value"] = "after"
        nested.add("second")
        source["added"] = "new"

        #expect(frozen.root["value"] == .string("before"))
        #expect(frozen.root["list"] == .array([.string("first")]))
        #expect(frozen.root["added"] == nil)
    }

    @Test("A self-referencing dictionary freezes without recursing")
    func selfCycleFreezesDeterministically() {
        let source = NSMutableDictionary()
        source["name"] = "root"
        source["self"] = source

        let frozen = FrozenPropertyList(values: source as! [String: Any])

        #expect(frozen.root["name"] == .string("root"))
        #expect(frozen.root["self"] == .dictionary([
            "self": .unsupported(reason: .cyclicDictionary, sourceType: NSDictionary.self),
            "name": .string("root"),
        ]))
    }

    @Test("An indirect cycle through an array freezes without recursing")
    func indirectCycleFreezesDeterministically() {
        let array = NSMutableArray()
        let dictionary = NSMutableDictionary()
        array.add(dictionary)
        dictionary["back"] = array

        let frozen = FrozenPropertyList(values: ["cycle": array])

        #expect(frozen.root["cycle"] == .array([.dictionary(
            ["back": .unsupported(reason: .cyclicArray, sourceType: NSArray.self)]
        )]))
    }

    @Test("A shared sibling is an alias, not a cycle, and is frozen twice")
    func sharedSiblingIsNotACycle() {
        let shared = NSMutableDictionary()
        shared["value"] = "shared"
        let root = NSMutableDictionary()
        root["first"] = shared
        root["second"] = shared

        let frozen = FrozenPropertyList(values: root as! [String: Any])

        let expected = PropertyListValue.dictionary(["value": .string("shared")])
        #expect(frozen.root["first"] == expected)
        #expect(frozen.root["second"] == expected)
    }

    @Test("An unsupported value keeps only its type name")
    func unsupportedValueKeepsTypeNameOnly() {
        let marker = NSObject()
        let frozen = FrozenPropertyList(values: ["bad": marker])

        #expect(frozen.root["bad"] == .unsupported(reason: .unsupportedType, sourceType: NSObject.self))
    }

    @Test("A nested dictionary with a non-String key preserves the whole branch as unsupported")
    func nestedNonStringKeyPreservesBranch() {
        let nested = NSMutableDictionary()
        nested["present"] = "value"
        nested[NSNumber(value: 1)] = "invalid-key"

        let frozen = FrozenPropertyList(values: [
            "mixed": nested,
            "healthy": "top-level",
        ])

        #expect(
            frozen.root["mixed"]
                == .unsupported(reason: .unsupportedType, sourceType: NSDictionary.self)
        )
        #expect(frozen.root["healthy"] == .string("top-level"))
        #expect(frozen.root["absent"] == nil)
    }
}
