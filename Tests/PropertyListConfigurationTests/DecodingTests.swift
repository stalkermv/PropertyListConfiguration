//
//  DecodingTests.swift
//  PropertyListConfigurationTests
//
//  Created by Valeriy Malishevskyi on 03.10.2026.
//

import Configuration
import Foundation
import Testing
@testable import PropertyListConfiguration

@Suite("Property List Decoding")
struct DecodingTests {
    private func read(_ value: Any, as type: ConfigType) throws -> ConfigContent? {
        try FrozenPropertyListLookup(FrozenPropertyList(values: ["v": value]), secretsSpecifier: .none)
            .value(forKey: AbsoluteConfigKey(["v"]), type: type).value?.content
    }

    @Test("All ten config types decode from native plist values")
    func decodesAllTypes() throws {
        #expect(try read("text", as: .string) == .string("text"))
        #expect(try read(7, as: .int) == .int(7))
        #expect(try read(1.25, as: .double) == .double(1.25))
        #expect(try read(true, as: .bool) == .bool(true))
        #expect(try read(Data([0x01, 0x02]), as: .bytes) == .bytes([0x01, 0x02]))
        #expect(try read(["a", "b"], as: .stringArray) == .stringArray(["a", "b"]))
        #expect(try read([1, 2], as: .intArray) == .intArray([1, 2]))
        #expect(try read([1.5, 2.5], as: .doubleArray) == .doubleArray([1.5, 2.5]))
        #expect(try read([true, false], as: .boolArray) == .boolArray([true, false]))
        #expect(try read([Data([0x01]), Data([0x02, 0x03])], as: .byteChunkArray) == .byteChunkArray([[0x01], [0x02, 0x03]]))
    }

    @Test("An empty array is valid for every array type")
    func emptyArrays() throws {
        let empty = [Any]()
        #expect(try read(empty, as: .stringArray) == .stringArray([]))
        #expect(try read(empty, as: .intArray) == .intArray([]))
        #expect(try read(empty, as: .doubleArray) == .doubleArray([]))
        #expect(try read(empty, as: .boolArray) == .boolArray([]))
        #expect(try read(empty, as: .byteChunkArray) == .byteChunkArray([]))
    }

    @Test("Mixed arrays and wrong shapes are rejected")
    func rejectsWrongShapes() {
        #expect(throws: (any Error).self) { try read(["a", 2], as: .stringArray) }
        #expect(throws: (any Error).self) { try read([1, "b"], as: .intArray) }
        #expect(throws: (any Error).self) { try read([Data([1]), "b"], as: .byteChunkArray) }
        #expect(throws: (any Error).self) { try read("text", as: .int) }
        #expect(throws: (any Error).self) { try read(1, as: .stringArray) }
        #expect(throws: (any Error).self) { try read("AAEC", as: .bytes) }
    }

    @Test("Integers convert only when exact")
    func exactIntegers() throws {
        #expect(try read(3.0, as: .int) == .int(3))
        #expect(throws: (any Error).self) { try read(3.5, as: .int) }
        #expect(throws: (any Error).self) { try read(Double.nan, as: .int) }
        #expect(throws: (any Error).self) { try read(Double.infinity, as: .int) }
        #expect(throws: (any Error).self) { try read(Double.greatestFiniteMagnitude, as: .int) }
        #expect(try read(Int64.max, as: .int) == .int(Int(Int64.max)))
        #expect(try read(Int64.min, as: .int) == .int(Int(Int64.min)))
        #expect(try read(Int8.min, as: .int) == .int(-128))
    }

    @Test("Unsigned values above Int.max are refused for Int instead of wrapping")
    func unsignedDoesNotWrap() throws {
        #expect(throws: (any Error).self) { try read(NSNumber(value: UInt64.max), as: .int) }
        #expect(throws: (any Error).self) { try read(NSNumber(value: UInt64(Int.max) + 1), as: .int) }
        #expect(try read(UInt64(1) << 63, as: .double) == .double(9_223_372_036_854_775_808))
        #expect(throws: (any Error).self) { try read([1, NSNumber(value: UInt64.max)], as: .intArray) }
    }

    @Test("Doubles convert only when exact")
    func exactDoubles() throws {
        #expect(try read(UInt64(1) << 53, as: .double) == .double(9_007_199_254_740_992))
        let justPastExact = UInt64(1) << 53 | 1
        #expect(throws: (any Error).self) { try read(Int64(justPastExact), as: .double) }
        #expect(throws: (any Error).self) { try read(UInt64(justPastExact), as: .double) }
        #expect(throws: (any Error).self) { try read(Int64.max, as: .double) }
        #expect(try read(Int64.min, as: .double) == .double(-9_223_372_036_854_775_808))
        #expect(try read([1, 2, 3], as: .doubleArray) == .doubleArray([1, 2, 3]))
        #expect(throws: (any Error).self) { try read([1.0, NSNumber(value: UInt64.max)], as: .doubleArray) }
    }

    @Test("Booleans convert to 1 and 0, and any non-zero number is true")
    func booleans() throws {
        #expect(try read(true, as: .int) == .int(1))
        #expect(try read(false, as: .double) == .double(0))
        #expect(try read(5, as: .bool) == .bool(true))
        #expect(try read(0, as: .bool) == .bool(false))
        #expect(try read(Double.nan, as: .bool) == .bool(true))
        #expect(try read([true, false], as: .intArray) == .intArray([1, 0]))
    }
}
