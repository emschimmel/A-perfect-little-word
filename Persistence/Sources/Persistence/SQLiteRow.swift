import Foundation

enum SQLiteRow {
    static func int64(_ value: SQLValue?) -> Int64? {
        guard case .int(let value)? = value else { return nil }
        return value
    }

    static func string(_ value: SQLValue?) -> String? {
        guard case .text(let value)? = value else { return nil }
        return value
    }

    static func data(_ value: SQLValue?) -> Data? {
        guard case .blob(let value)? = value else { return nil }
        return value
    }

    static func double(_ value: SQLValue?) -> Double? {
        guard case .real(let value)? = value else { return nil }
        return value
    }
}

extension Array where Element == SQLValue {
    func value(at index: Int) -> SQLValue? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }

    func int64(at index: Int) -> Int64? { SQLiteRow.int64(value(at: index)) }
    func string(at index: Int) -> String? { SQLiteRow.string(value(at: index)) }
    func data(at index: Int) -> Data? { SQLiteRow.data(value(at: index)) }
    func double(at index: Int) -> Double? { SQLiteRow.double(value(at: index)) }
}

extension SQLiteDatabase {
    func scalar(_ sql: String, _ params: [SQLValue] = []) throws -> SQLValue? {
        try query(sql, params).first?.first
    }
}
