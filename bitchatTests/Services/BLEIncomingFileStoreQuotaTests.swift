import Foundation
import Testing
@testable import bitchat

@Suite("BLEIncomingFileStore quotas")
struct BLEIncomingFileStoreQuotaTests {
    private func makeTempStore() throws -> (store: BLEIncomingFileStore, root: URL, cleanup: () -> Void) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("bitchat-quota-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = BLEIncomingFileStore(baseDirectory: root)
        return (store, root, { try? FileManager.default.removeItem(at: root) })
    }

    private func setModificationDate(_ date: Date, at url: URL) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }

    @Test func outgoingQuotaEvictsOldestAcrossMediaKinds() throws {
        let (store, root, cleanup) = try makeTempStore()
        defer { cleanup() }

        let voice = root.appendingPathComponent("files/voicenotes/outgoing", isDirectory: true)
        let images = root.appendingPathComponent("files/images/outgoing", isDirectory: true)
        try FileManager.default.createDirectory(at: voice, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)

        let oldURL = voice.appendingPathComponent("voice_old.m4a")
        let newURL = images.appendingPathComponent("img_new.jpg")
        try Data(count: 60 * 1024 * 1024).write(to: oldURL)
        try Data(count: 45 * 1024 * 1024).write(to: newURL)
        try setModificationDate(Date(timeIntervalSinceNow: -3600), at: oldURL)
        try setModificationDate(Date(timeIntervalSinceNow: -60), at: newURL)

        store.enforceOutgoingQuota(reservingBytes: 10 * 1024 * 1024)

        #expect(!FileManager.default.fileExists(atPath: oldURL.path))
        #expect(FileManager.default.fileExists(atPath: newURL.path))
    }

    @Test func outgoingQuotaDoesNotEvictIncomingFiles() throws {
        let (store, root, cleanup) = try makeTempStore()
        defer { cleanup() }

        let incoming = root.appendingPathComponent("files/voicenotes/incoming", isDirectory: true)
        let outgoing = root.appendingPathComponent("files/voicenotes/outgoing", isDirectory: true)
        try FileManager.default.createDirectory(at: incoming, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outgoing, withIntermediateDirectories: true)

        let incomingURL = incoming.appendingPathComponent("voice_incoming.m4a")
        let outgoingOld = outgoing.appendingPathComponent("voice_out_old.m4a")
        let outgoingNew = outgoing.appendingPathComponent("voice_out_new.m4a")
        try Data(count: 80 * 1024 * 1024).write(to: incomingURL)
        try Data(count: 60 * 1024 * 1024).write(to: outgoingOld)
        try Data(count: 45 * 1024 * 1024).write(to: outgoingNew)
        try setModificationDate(Date(timeIntervalSinceNow: -7200), at: incomingURL)
        try setModificationDate(Date(timeIntervalSinceNow: -3600), at: outgoingOld)
        try setModificationDate(Date(timeIntervalSinceNow: -60), at: outgoingNew)

        store.enforceOutgoingQuota(reservingBytes: 10 * 1024 * 1024)

        #expect(FileManager.default.fileExists(atPath: incomingURL.path))
        #expect(!FileManager.default.fileExists(atPath: outgoingOld.path))
        #expect(FileManager.default.fileExists(atPath: outgoingNew.path))
    }

    @Test func incomingQuotaStillIgnoresOutgoingFiles() throws {
        let (store, root, cleanup) = try makeTempStore()
        defer { cleanup() }

        let incoming = root.appendingPathComponent("files/images/incoming", isDirectory: true)
        let outgoing = root.appendingPathComponent("files/images/outgoing", isDirectory: true)
        try FileManager.default.createDirectory(at: incoming, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outgoing, withIntermediateDirectories: true)

        let incomingOld = incoming.appendingPathComponent("img_old.jpg")
        let incomingNew = incoming.appendingPathComponent("img_new.jpg")
        let outgoingURL = outgoing.appendingPathComponent("img_out.jpg")
        try Data(count: 60 * 1024 * 1024).write(to: incomingOld)
        try Data(count: 45 * 1024 * 1024).write(to: incomingNew)
        try Data(count: 80 * 1024 * 1024).write(to: outgoingURL)
        try setModificationDate(Date(timeIntervalSinceNow: -3600), at: incomingOld)
        try setModificationDate(Date(timeIntervalSinceNow: -60), at: incomingNew)
        try setModificationDate(Date(timeIntervalSinceNow: -7200), at: outgoingURL)

        store.enforceQuota(reservingBytes: 10 * 1024 * 1024)

        #expect(!FileManager.default.fileExists(atPath: incomingOld.path))
        #expect(FileManager.default.fileExists(atPath: incomingNew.path))
        #expect(FileManager.default.fileExists(atPath: outgoingURL.path))
    }
}
