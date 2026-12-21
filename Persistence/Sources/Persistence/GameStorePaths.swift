import Foundation

enum GameStorePaths {
    enum BackupKind {
        case completedDay, gameOver, migration
    }

    static let databaseFileName = "game.sqlite"
    static let backupsDirectoryName = "backups"
    static let backupExtension = ".sqlite"

    /// Prefix without the separating dash, as passed to `backupFileName(prefix:now:)`.
    static func backupPrefix(for kind: BackupKind) -> String {
        switch kind {
        case .completedDay: return "game"
        case .gameOver: return "game-over"
        case .migration: return "migration"
        }
    }

    static let completedDayBackupPrefix = backupPrefix(for: .completedDay) + "-"
    static let gameOverBackupPrefix = backupPrefix(for: .gameOver) + "-"
    static let migrationBackupPrefix = backupPrefix(for: .migration) + "-"

    static func databaseURL(in folder: URL) -> URL {
        folder.appendingPathComponent(databaseFileName)
    }

    static func backupsURL(in folder: URL) -> URL {
        folder.appendingPathComponent(backupsDirectoryName)
    }

    static func isCompletedDayBackup(_ name: String) -> Bool {
        name.hasPrefix(completedDayBackupPrefix)
            && !name.hasPrefix(gameOverBackupPrefix)
            && name.hasSuffix(backupExtension)
    }

    static func isRecoveryBackupCandidate(_ name: String) -> Bool {
        (name.hasPrefix(completedDayBackupPrefix) || name.hasPrefix(migrationBackupPrefix))
            && name.hasSuffix(backupExtension)
    }

    static func recoveryBackupCandidates(_ names: [String]) -> [String] {
        names.filter { isRecoveryBackupCandidate($0) }
            .sorted { backupSortKey($0) > backupSortKey($1) }
    }

    static func isGameOverBackup(_ name: String) -> Bool {
        name.hasPrefix(gameOverBackupPrefix) && name.hasSuffix(backupExtension)
    }

    static func backupFileName(prefix: String, now: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        let seconds = floor(now.timeIntervalSince1970)
        let micros = Int((now.timeIntervalSince1970 - seconds) * 1_000_000)
        let stamp = formatter.string(from: Date(timeIntervalSince1970: seconds)) + String(format: "-%06d", micros)
        return "\(prefix)-\(stamp)-\(UUID().uuidString)\(backupExtension)"
    }

    static func backupSortKey(_ name: String) -> String {
        if name.hasPrefix(gameOverBackupPrefix) { return String(name.dropFirst(gameOverBackupPrefix.count)) }
        if name.hasPrefix(migrationBackupPrefix) { return String(name.dropFirst(migrationBackupPrefix.count)) }
        if name.hasPrefix(completedDayBackupPrefix) { return String(name.dropFirst(completedDayBackupPrefix.count)) }
        return name
    }
}
