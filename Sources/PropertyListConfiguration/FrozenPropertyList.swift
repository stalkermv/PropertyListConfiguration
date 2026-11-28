//
//  FrozenPropertyList.swift
//  PropertyListConfiguration
//
//  Created by Valeriy Malishevskyi on 03.10.2026.
//

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// A property-list graph copied into Swift value types.
///
/// The source is copied once, so later changes to the source dictionary, array or data are not
/// observed. Construction never fails: a cyclic or unsupported part of the graph is kept as an
/// unreadable value, and looking it up reports an error.
public struct FrozenPropertyList: Sendable {
    /// The frozen top-level dictionary.
    let root: [String: PropertyListValue]

    /// Creates an empty graph.
    public init() {
        self.root = [:]
    }

    /// Freezes a `[String: Any]` graph. The source is not retained.
    public init(values: [String: Any]) {
        self.root = Self.freezeDictionary(values as NSDictionary, path: [])
    }

    /// Freezes an `NSDictionary` graph. The source is not retained.
    public init(dictionary: NSDictionary) {
        self.root = Self.freezeDictionary(dictionary, path: [])
    }

    // MARK: - Freezing

    /// Freezes one dictionary level.
    ///
    /// `path` holds the containers on the current branch: one already on it is a cycle, one seen
    /// on another branch is a legal alias and is frozen again.
    private static func freezeDictionary(
        _ dictionary: NSDictionary,
        path: [ObjectIdentifier]
    ) -> [String: PropertyListValue] {
        let identifier = ObjectIdentifier(dictionary)
        guard !path.contains(identifier) else { return [:] }

        var result: [String: PropertyListValue] = [:]
        let nested = path + [identifier]
        for case let key as String in dictionary.allKeys {
            guard let value = dictionary.object(forKey: key) else { continue }
            result[key] = freeze(value, path: nested, cyclicPath: nested)
        }
        return result
    }

    /// Freezes one value of any type.
    private static func freeze(
        _ value: Any,
        path: [ObjectIdentifier],
        cyclicPath: [ObjectIdentifier]
    ) -> PropertyListValue {
        switch value {
        case let string as String:
            return .string(string)

        case let data as Data:
            return .data(data)

        case let number as NSNumber:
            return freezeNumber(number)

        case let dictionary as NSDictionary:
            if cyclicPath.contains(ObjectIdentifier(dictionary)) {
                return .unsupported(reason: .cyclicDictionary, sourceType: NSDictionary.self)
            }
            // A non-String key makes the whole branch unreadable rather than partly visible.
            guard dictionary.allKeys.allSatisfy({ $0 is String }) else {
                return .unsupported(reason: .unsupportedType, sourceType: NSDictionary.self)
            }
            return .dictionary(freezeDictionary(dictionary, path: path))

        case let array as NSArray:
            if cyclicPath.contains(ObjectIdentifier(array)) {
                return .unsupported(reason: .cyclicArray, sourceType: NSArray.self)
            }
            return freezeArray(array, path: path)

        default:
            // Keep only the metatype, so the object (possibly a secret) is not retained.
            return .unsupported(reason: .unsupportedType, sourceType: Swift.type(of: value))
        }
    }

    /// Freezes one array, using the same path rule as dictionaries.
    private static func freezeArray(
        _ array: NSArray,
        path: [ObjectIdentifier]
    ) -> PropertyListValue {
        let identifier = ObjectIdentifier(array)
        guard !path.contains(identifier) else {
            return .unsupported(reason: .cyclicArray, sourceType: NSArray.self)
        }

        let nested = path + [identifier]
        var elements: [PropertyListValue] = []
        elements.reserveCapacity(array.count)
        for index in 0..<array.count {
            elements.append(freeze(array.object(at: index), path: nested, cyclicPath: nested))
        }
        return .array(elements)
    }

    /// Classifies an `NSNumber` without losing information.
    ///
    /// A plist Boolean is checked first, because it also bridges to a number. Values above
    /// `Int.max` stay unsigned instead of wrapping.
    private static func freezeNumber(_ number: NSNumber) -> PropertyListValue {
        #if canImport(CoreFoundation)
        if CFGetTypeID(number) == CFBooleanGetTypeID() {
            return .bool(number.boolValue)
        }

        let cfNumber = number as CFNumber
        switch CFNumberGetType(cfNumber) {
        case .sInt8Type, .charType, .sInt16Type, .shortType, .sInt32Type, .intType, .sInt64Type,
            .longLongType, .nsIntegerType, .longType, .cfIndexType:
            return freezeSignedInteger(number)
        case .float32Type, .floatType, .float64Type, .doubleType, .cgFloatType:
            // An integer stored in `[String: Any]` can arrive typed as a double; its text has
            // no decimal point or exponent, which tells it apart from a real floating value.
            if !number.stringValue.contains(".")
                && !number.stringValue.contains("e")
                && !number.stringValue.contains("E")
            {
                return freezeSignedInteger(number)
            }
            return .double(number.doubleValue)
        default:
            return .double(number.doubleValue)
        }
        #else
        return .double(number.doubleValue)
        #endif
    }

    /// Freezes an integer as `Int` when it fits, otherwise as `UInt64`, never wrapping.
    ///
    /// The boxed text decides, because `int64Value` silently wraps values above `Int64.max`.
    private static func freezeSignedInteger(_ number: NSNumber) -> PropertyListValue {
        let asInt64 = number.int64Value
        if String(asInt64) == number.stringValue,
            let asInt = Int(exactly: asInt64)
        {
            return .int(asInt)
        }

        let asUInt64 = number.uint64Value
        if String(asUInt64) == number.stringValue {
            return .uint(asUInt64)
        }

        return .double(number.doubleValue)
    }
}
