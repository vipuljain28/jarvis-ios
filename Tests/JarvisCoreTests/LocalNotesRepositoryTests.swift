import XCTest
@testable import JarvisCore

final class LocalNotesRepositoryTests: XCTestCase {
    func testCreateAndReopenPersistsNote() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let databaseURL = directory.appendingPathComponent("notes.sqlite")

        let repository = try SQLiteNotesRepository(databaseURL: databaseURL)
        let created = try await repository.create(title: "  Project plan  ", body: "First draft")
        XCTAssertEqual(created.title, "Project plan")
        XCTAssertEqual(created.body, "First draft")

        let reopened = try SQLiteNotesRepository(databaseURL: databaseURL)
        let loaded = try await reopened.get(id: created.id)
        XCTAssertEqual(loaded.id, created.id)
        XCTAssertEqual(loaded.title, created.title)
        XCTAssertEqual(loaded.body, created.body)
        XCTAssertEqual(loaded.updatedAt.timeIntervalSince1970, created.updatedAt.timeIntervalSince1970, accuracy: 0.00001)
        XCTAssertEqual(
            loaded.createdAt.timeIntervalSince1970,
            created.createdAt.timeIntervalSince1970,
            accuracy: 0.00001
        )
    }

    func testBodyRoundTripsUnicodeAndEmbeddedNullCharacters() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))
        let body = "हिंदी 🇮🇳 before\0after"
        let created = try await repository.create(title: "Multilingual", body: body)
        let loaded = try await repository.get(id: created.id)
        XCTAssertEqual(loaded.body, body)
    }

    func testSearchMatchesTitleAndBodyWithoutTreatingWildcardsAsOperators() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))

        let titleMatch = try await repository.create(title: "Release Checklist", body: "Before deployment")
        _ = try await repository.create(title: "Personal", body: "Remember the release meeting")
        _ = try await repository.create(title: "Other", body: "100% ready")

        let matches = try await repository.search(query: "release", limit: 10)
        XCTAssertEqual(matches.count, 2)
        XCTAssertTrue(matches.contains(where: { $0.id == titleMatch.id }))
        XCTAssertTrue(matches.contains(where: { $0.title == "Personal" }))

        let literalPercent = try await repository.search(query: "%", limit: 10)
        XCTAssertEqual(literalPercent.map(\.title), ["Other"])
    }

    func testUpdatePreservesCreationDateAndDeleteRemovesNote() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))
        let created = try await repository.create(title: "Draft", body: "Old body")
        let updated = try await repository.update(id: created.id, title: "Final", body: "New body")

        XCTAssertEqual(updated.title, "Final")
        XCTAssertEqual(updated.body, "New body")
        XCTAssertEqual(
            updated.createdAt.timeIntervalSince1970,
            created.createdAt.timeIntervalSince1970,
            accuracy: 0.00001
        )

        try await repository.delete(id: created.id)
        do {
            _ = try await repository.get(id: created.id)
            XCTFail("Deleted note should not be returned")
        } catch {
            XCTAssertEqual(error as? NotesRepositoryError, .notFound)
        }
    }

    func testValidationRejectsBlankTitleOversizedFieldsAndEmptySearch() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))

        do {
            _ = try await repository.create(title: "  \n", body: "Body")
            XCTFail("Blank title should be rejected")
        } catch {
            XCTAssertEqual(error as? NotesRepositoryError, .invalidTitle)
        }

        do {
            _ = try await repository.create(title: String(repeating: "x", count: 161), body: "Body")
            XCTFail("Oversized title should be rejected")
        } catch {
            XCTAssertEqual(error as? NotesRepositoryError, .titleTooLong)
        }

        do {
            _ = try await repository.create(title: "Valid", body: String(repeating: "x", count: 12_001))
            XCTFail("Oversized body should be rejected")
        } catch {
            XCTAssertEqual(error as? NotesRepositoryError, .bodyTooLong)
        }

        do {
            _ = try await repository.search(query: "   ", limit: 10)
            XCTFail("Empty search should be rejected")
        } catch {
            XCTAssertEqual(error as? NotesRepositoryError, .invalidQuery)
        }
    }

    func testUpdateRequiresAtLeastOneFieldAndMissingDeleteFails() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))
        let unknownID = UUID()

        do {
            _ = try await repository.update(id: unknownID, title: nil, body: nil)
            XCTFail("Empty update should be rejected")
        } catch {
            XCTAssertEqual(error as? NotesRepositoryError, .noChanges)
        }

        do {
            try await repository.delete(id: unknownID)
            XCTFail("Missing note should not be deleted")
        } catch {
            XCTAssertEqual(error as? NotesRepositoryError, .notFound)
        }
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("JarvisNotesTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
