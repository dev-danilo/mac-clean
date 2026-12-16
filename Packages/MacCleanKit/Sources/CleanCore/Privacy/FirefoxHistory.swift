import Foundation
import SQLite3

enum FirefoxHistory {
    struct Failure: Error {
        let message: String
    }

    private static let historyTables = [
        "moz_historyvisits", "moz_historyvisits_extra", "moz_inputhistory", "moz_places_extra", "moz_places_metadata",
        "moz_places_metadata_search_queries", "moz_places_metadata_snapshots", "moz_places_metadata_snapshots_extra",
        "moz_places_metadata_snapshots_groups", "moz_newtab_shortcuts_interaction"
    ]

    static func erase(at database: URL) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW
        guard sqlite3_open_v2(database.path(percentEncoded: false), &handle, flags, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw Failure(message: "places.sqlite")
        }
        defer { sqlite3_close(handle) }
        sqlite3_busy_timeout(handle, 2000)
        let tables = tableNames(handle)
        guard tables.contains("moz_places"), tables.contains("moz_bookmarks") else {
            throw Failure(message: "places.sqlite")
        }
        var statements = ["PRAGMA secure_delete = ON", "BEGIN IMMEDIATE"]
        for table in historyTables where tables.contains(table) {
            statements.append("DELETE FROM \(table)")
        }
        let bookmarked = "SELECT fk FROM moz_bookmarks WHERE fk IS NOT NULL"
        if tables.contains("moz_annos") {
            statements.append("DELETE FROM moz_annos WHERE place_id NOT IN (\(bookmarked))")
        }
        var removal = "DELETE FROM moz_places WHERE foreign_count = 0 AND id NOT IN (\(bookmarked))"
        if tables.contains("moz_keywords") {
            removal += " AND id NOT IN (SELECT place_id FROM moz_keywords WHERE place_id IS NOT NULL)"
        }
        statements.append(removal)
        statements.append("UPDATE moz_places SET visit_count = 0, last_visit_date = NULL")
        if tables.contains("moz_origins") {
            statements.append("DELETE FROM moz_origins WHERE id NOT IN (SELECT origin_id FROM moz_places WHERE origin_id IS NOT NULL)")
        }
        statements.append("COMMIT")
        for statement in statements {
            guard sqlite3_exec(handle, statement, nil, nil, nil) == SQLITE_OK else {
                let message = String(cString: sqlite3_errmsg(handle))
                sqlite3_exec(handle, "ROLLBACK", nil, nil, nil)
                throw Failure(message: message)
            }
        }
        for statement in ["VACUUM", "PRAGMA wal_checkpoint(TRUNCATE)"] {
            sqlite3_exec(handle, statement, nil, nil, nil)
        }
    }

    private static func tableNames(_ handle: OpaquePointer) -> Set<String> {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(handle, "SELECT name FROM sqlite_master WHERE type = 'table'", -1, &statement, nil) == SQLITE_OK else {
            return []
        }
        var names: Set<String> = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let text = sqlite3_column_text(statement, 0) {
                names.insert(String(cString: text))
            }
        }
        return names
    }
}
