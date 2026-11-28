//
//  PropertyListValue+Decoding.swift
//  PropertyListConfiguration
//
//  Created by Valeriy Malishevskyi on 03.10.2026.
//

import Configuration

extension PropertyListValue {
    /// Decodes this value as `type`.
    ///
    /// Numbers convert only when the conversion is exact. `Bool` converts to `1`/`0` and back;
    /// any non-zero number, including `NaN`, is `true`, as in swift-configuration.
    ///
    /// - Throws: ``DecodeError`` when this value cannot be read as `type`.
    func decoded(as type: ConfigType) throws -> ConfigContent {
        switch type {
        case .string:
            guard case .string(let string) = self else { throw DecodeError.mismatch }
            return .string(string)

        case .bool:
            guard let number = self.number else { throw DecodeError.mismatch }
            return .bool(number.boolValue)

        case .int:
            guard let number = self.number else { throw DecodeError.mismatch }
            guard let int = number.exactlyRepresentableAsInt else { throw DecodeError.mismatch }
            return .int(int)

        case .double:
            guard let number = self.number,
                let exact = number.exactlyRepresentableAsDouble
            else { throw DecodeError.mismatch }
            return .double(exact)

        case .bytes:
            guard case .data(let data) = self else { throw DecodeError.mismatch }
            return .bytes([UInt8](data))

        case .byteChunkArray:
            guard case .array(let elements) = self else { throw DecodeError.mismatch }
            return .byteChunkArray(try elements.map { element in
                guard case .data(let data) = element else { throw DecodeError.mismatch }
                return [UInt8](data)
            })

        case .stringArray:
            guard case .array(let elements) = self else { throw DecodeError.mismatch }
            return .stringArray(try elements.map { element in
                guard case .string(let string) = element else { throw DecodeError.mismatch }
                return string
            })

        case .intArray:
            guard case .array(let elements) = self else { throw DecodeError.mismatch }
            return .intArray(try elements.map { element in
                guard let number = element.number,
                    let int = number.exactlyRepresentableAsInt
                else { throw DecodeError.mismatch }
                return int
            })

        case .doubleArray:
            guard case .array(let elements) = self else { throw DecodeError.mismatch }
            return .doubleArray(try elements.map { element in
                guard let number = element.number,
                    let exact = number.exactlyRepresentableAsDouble
                else { throw DecodeError.mismatch }
                return exact
            })

        case .boolArray:
            guard case .array(let elements) = self else { throw DecodeError.mismatch }
            return .boolArray(try elements.map { element in
                guard let number = element.number else { throw DecodeError.mismatch }
                return number.boolValue
            })
        }
    }

    /// This value as a plist number, or `nil` when it is not one.
    var number: FrozenNumber? {
        switch self {
        case .bool(let bool): .bool(bool)
        case .int(let int): .int(int)
        case .uint(let uint): .uint(uint)
        case .double(let double): .double(double)
        default: nil
        }
    }
}

/// A plist number, keeping booleans, signed, unsigned and floating values distinct.
enum FrozenNumber: Sendable, Equatable {
    case bool(Bool)
    case int(Int)
    case uint(UInt64)
    case double(Double)

    /// The value as a `Double` only when the conversion is exact.
    var exactlyRepresentableAsDouble: Double? {
        switch self {
        case .bool(let bool): bool ? 1 : 0
        case .int(let int): Double(exactly: int)
        case .uint(let uint): Double(exactly: uint)
        case .double(let double): double
        }
    }

    /// The value as a `Bool`: any non-zero number, including `NaN`, is `true`.
    var boolValue: Bool {
        switch self {
        case .bool(let bool): bool
        case .int(let int): int != 0
        case .uint(let uint): uint != 0
        case .double(let double): double != 0
        }
    }

    /// The value as an `Int` only when it is exactly representable.
    var exactlyRepresentableAsInt: Int? {
        switch self {
        case .bool(let bool): bool ? 1 : 0
        case .int(let int): int
        case .uint(let uint): Int(exactly: uint)
        case .double(let double): Int(exactly: double)
        }
    }
}

extension PropertyListValue {
    /// A frozen value that cannot be read as the requested type. It carries no value.
    enum DecodeError: Error, Sendable, Equatable {
        case mismatch
    }
}