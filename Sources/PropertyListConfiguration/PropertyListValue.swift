//
//  PropertyListValue.swift
//  PropertyListConfiguration
//
//  Created by Valeriy Malishevskyi on 03.10.2026.
//

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// A frozen property-list value.
///
/// Every case is a Swift value type, so a frozen value is `Sendable` and cannot change after it
/// was created. A value of an unsupported type keeps only its metatype, never the object itself.
enum PropertyListValue: Sendable, Equatable {
    case string(String)
    case bool(Bool)
    case int(Int)
    /// An unsigned integer above `Int.max`, kept unsigned rather than wrapped.
    case uint(UInt64)
    case double(Double)
    case data(Data)
    case array([PropertyListValue])
    case dictionary([String: PropertyListValue])
    /// A value that cannot be read as configuration data.
    case unsupported(reason: UnsupportedReason, sourceType: Any.Type)

    /// Why a value could not be frozen.
    enum UnsupportedReason: Sendable, CustomStringConvertible {
        /// The Foundation type is not a property-list type.
        case unsupportedType
        /// The dictionary is already on the current path: the graph is cyclic.
        case cyclicDictionary
        /// The array is already on the current path: the graph is cyclic.
        case cyclicArray

        var description: String {
            switch self {
            case .unsupportedType: "unsupportedType"
            case .cyclicDictionary: "cyclicDictionary"
            case .cyclicArray: "cyclicArray"
            }
        }
    }

    static func == (lhs: PropertyListValue, rhs: PropertyListValue) -> Bool {
        switch (lhs, rhs) {
        case (.string(let l), .string(let r)): l == r
        case (.bool(let l), .bool(let r)): l == r
        case (.int(let l), .int(let r)): l == r
        case (.uint(let l), .uint(let r)): l == r
        case (.double(let l), .double(let r)): l == r
        case (.data(let l), .data(let r)): l == r
        case (.array(let l), .array(let r)): l == r
        case (.dictionary(let l), .dictionary(let r)): l == r
        case let (.unsupported(lr, lt), .unsupported(rr, rt)):
            lr == rr && ObjectIdentifier(lt) == ObjectIdentifier(rt)
        default: false
        }
    }
}

extension PropertyListValue {
    /// The metatype of the source value.
    var sourceType: Any.Type {
        switch self {
        case .string: String.self
        case .bool: Bool.self
        case .int, .uint, .double: NSNumber.self
        case .data: Data.self
        case .array: NSArray.self
        case .dictionary: NSDictionary.self
        case .unsupported(_, let type): type
        }
    }

    /// Whether a lookup that reaches this value must fail instead of reporting a missing key.
    var isUnreadable: Bool {
        if case .unsupported = self { return true }
        return false
    }
}
