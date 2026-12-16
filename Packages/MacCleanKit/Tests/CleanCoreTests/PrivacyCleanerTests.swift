import Foundation
import SQLite3
import SystemTools
import Testing
@testable import CleanCore

@Suite("Privacy")
struct PrivacyCleanerTests {
    let sandbox: Sandbox

    init() throws {
        sandbox = try Sandbox()
    }

    private func cleaner() throws -> PrivacyCleaner {
        PrivacyCleaner(policy: try sandbox.policy(), remover: FakeRemover(trash: sandbox.url("FakeTrash")))
    }

    private func execute(_ sql: String, at database: URL) throws {
        var handle: OpaquePointer?
        try #require(sqlite3_open(database.path(percentEncoded: false), &handle) == SQLITE_OK)
        defer { sqlite3_close(handle) }
        try #require(sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK)
    }

    private func count(_ sql: String, at database: URL) throws -> Int {
        var handle: OpaquePointer?
        try #require(sqlite3_open(database.path(percentEncoded: false), &handle) == SQLITE_OK)
        defer { sqlite3_close(handle) }
        var statement: OpaquePointer?
        try #require(sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        try #require(sqlite3_step(statement) == SQLITE_ROW)
        return Int(sqlite3_column_int(statement, 0))
    }

    private func places() throws -> URL {
        let database = sandbox.home("Library/Application Support/Firefox/Profiles/x.default/places.sqlite")
        try sandbox.makeFolder(database.deletingLastPathComponent())
        try execute(
            """
            CREATE TABLE moz_origins (id INTEGER PRIMARY KEY, prefix TEXT NOT NULL, host TEXT NOT NULL, frecency INTEGER NOT NULL);
            CREATE TABLE moz_places (id INTEGER PRIMARY KEY, url LONGVARCHAR, title LONGVARCHAR, visit_count INTEGER DEFAULT 0, last_visit_date INTEGER, guid TEXT, foreign_count INTEGER DEFAULT 0 NOT NULL, origin_id INTEGER REFERENCES moz_origins(id));
            CREATE TABLE moz_bookmarks (id INTEGER PRIMARY KEY, type INTEGER, fk INTEGER DEFAULT NULL, parent INTEGER, title LONGVARCHAR);
            CREATE TABLE moz_keywords (id INTEGER PRIMARY KEY AUTOINCREMENT, keyword TEXT UNIQUE, place_id INTEGER, post_data TEXT);
            CREATE TABLE moz_historyvisits (id INTEGER PRIMARY KEY, from_visit INTEGER, place_id INTEGER, visit_date INTEGER);
            CREATE TABLE moz_inputhistory (place_id INTEGER NOT NULL, input LONGVARCHAR NOT NULL, use_count INTEGER, PRIMARY KEY (place_id, input));
            CREATE TABLE moz_annos (id INTEGER PRIMARY KEY, place_id INTEGER NOT NULL, content LONGVARCHAR);
            CREATE TABLE moz_places_metadata (id INTEGER PRIMARY KEY, place_id INTEGER NOT NULL);
            CREATE TABLE moz_places_metadata_search_queries (id INTEGER PRIMARY KEY, terms TEXT NOT NULL UNIQUE);
            INSERT INTO moz_origins VALUES (1, 'https://', 'kept.example', 1), (2, 'https://', 'gone.example', 1), (3, 'https://', 'keyword.example', 1);
            INSERT INTO moz_places VALUES (1, 'https://kept.example', 'Kept', 3, 9, 'a', 1, 1), (2, 'https://gone.example', 'Gone', 1, 9, 'b', 0, 2), (3, 'https://keyword.example', 'Keyword', 1, 9, 'c', 0, 3);
            INSERT INTO moz_bookmarks VALUES (1, 1, 1, 0, 'Kept'), (2, 2, NULL, 0, 'Folder');
            INSERT INTO moz_keywords VALUES (1, 'kw', 3, NULL);
            INSERT INTO moz_historyvisits VALUES (1, 0, 1, 9), (2, 0, 2, 9);
            INSERT INTO moz_inputhistory VALUES (2, 'go', 1);
            INSERT INTO moz_annos VALUES (1, 2, 'file:///download'), (2, 1, 'note');
            INSERT INTO moz_places_metadata VALUES (1, 2);
            INSERT INTO moz_places_metadata_search_queries VALUES (1, 'secret search');
            """,
            at: database
        )
        return database
    }

    private func confirmation(_ urls: [URL]) -> DeletionConfirmation {
        DeletionConfirmation(items: urls, gesture: .confirmedInAccessibleDialog)
    }

    @Test("Erasing Firefox history keeps the bookmarks and their pages")
    func firefoxBookmarks() async throws {
        let database = try places()
        let request = PrivacyRequest(browser: .firefox, kind: .history, urls: [database])
        let outcomes = try await cleaner().clean([request], confirmation: confirmation([database]), isOpen: { _ in false })
        #expect(outcomes[request] == .cleaned)
        #expect(try count("SELECT COUNT(*) FROM moz_bookmarks", at: database) == 2)
        #expect(try count("SELECT COUNT(*) FROM moz_places", at: database) == 2)
        #expect(try count("SELECT COUNT(*) FROM moz_origins", at: database) == 2)
        #expect(try count("SELECT COUNT(*) FROM moz_historyvisits", at: database) == 0)
        #expect(try count("SELECT COUNT(*) FROM moz_inputhistory", at: database) == 0)
        #expect(try count("SELECT COUNT(*) FROM moz_keywords", at: database) == 1)
        #expect(try count("SELECT COUNT(*) FROM moz_annos", at: database) == 1)
        #expect(try count("SELECT COUNT(*) FROM moz_places_metadata", at: database) == 0)
        #expect(try count("SELECT COUNT(*) FROM moz_places_metadata_search_queries", at: database) == 0)
    }

    @Test("Erasing history for good needs the hold")
    func needsHold() async throws {
        let database = try places()
        let request = PrivacyRequest(browser: .firefox, kind: .history, urls: [database])
        let outcomes = try await cleaner().clean([request], confirmation: nil, isOpen: { _ in false })
        #expect(outcomes[request] == .needsConfirmation)
        #expect(try count("SELECT COUNT(*) FROM moz_historyvisits", at: database) == 2)
    }

    @Test("An open browser is skipped")
    func openBrowser() async throws {
        let history = try sandbox.makeFile(sandbox.home("Library/Application Support/Google/Chrome/Default/History"))
        let request = PrivacyRequest(browser: .chrome, kind: .history, urls: [history])
        let outcomes = try await cleaner().clean([request], confirmation: nil, isOpen: { _ in true })
        #expect(outcomes[request] == .browserOpen)
        #expect(sandbox.exists(history))
    }

    @Test("Bookmarks and passwords are refused even when asked for", arguments: ["Bookmarks", "Login Data", "Bookmarks.plist", "logins.json", "key4.db"])
    func protectedFiles(name: String) async throws {
        let file = try sandbox.makeFile(sandbox.home("Library/Application Support/Google/Chrome/Default/\(name)"))
        let request = PrivacyRequest(browser: .chrome, kind: .history, urls: [file])
        let outcomes = try await cleaner().clean([request], confirmation: nil, isOpen: { _ in false })
        #expect(outcomes[request] != .cleaned)
        #expect(sandbox.exists(file))
    }

    @Test("Safari's own cookies and cache can be cleaned")
    func safari() async throws {
        let cookies = try sandbox.makeFile(sandbox.home(PrivacyPaths.safariCookies[0]))
        let request = PrivacyRequest(browser: .safari, kind: .cookies, urls: [cookies])
        let outcomes = try await cleaner().clean([request], confirmation: nil, isOpen: { _ in false })
        #expect(outcomes[request] == .cleaned)
        #expect(!sandbox.exists(cookies))
    }
}
