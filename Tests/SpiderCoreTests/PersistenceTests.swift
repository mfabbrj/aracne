import Foundation
import Testing
@testable import SpiderCore

@Suite("Persistence")
struct PersistenceTests {
    func sample() -> SaveData {
        var s = SaveData(spider: SpiderRecord(name: "Tessa", appearanceSeed: 1234))
        s.spider.totalXP = 812.5
        s.stats.cursorFlees = 3
        s.bestiary[.moth] = BestiaryEntry(species: .moth)
        s.bestiary[.moth]?.captures = 2
        s.calendar["2026-12-01"] = 3600
        s.molts.append(MoltRecord(date: Date(timeIntervalSince1970: 1_700_000_000), moltNumber: 1, level: 4, sizeFactor: 0.85,
                                  appearanceSeed: 1234, materialName: "Ambra traslucida", imageFile: "m.png", ageSecondsAtMolt: 999))
        s.settings.spiderScale = 1.3
        s.web = SpiderWeb(hub: Vec2(300, 300), radius: 90, terrain: TestSupport.terrain, seed: 4).blueprint
        // Saves keep millisecond precision; use ms-exact dates for equality checks.
        let fixed = Date(timeIntervalSince1970: 1_765_000_000.125)
        s.spider.birthDate = fixed
        s.web?.createdAt = fixed
        return s
    }

    @Test func roundTrip() throws {
        let store = SaveStore(directory: TestSupport.tempDir())
        let s = sample()
        try store.write(s)
        let loaded = try #require(try store.load())
        #expect(loaded.spider == s.spider)
        #expect(loaded.bestiary == s.bestiary)
        #expect(loaded.calendar == s.calendar)
        #expect(loaded.molts == s.molts)
        #expect(loaded.settings == s.settings)
        #expect(loaded.web == s.web)
        #expect(loaded.stats == s.stats)
    }

    @Test func firstLaunchHasNoSave() throws {
        let store = SaveStore(directory: TestSupport.tempDir())
        #expect(try store.load() == nil)
    }

    @Test func corruptedSaveFallsBackToBackup() throws {
        let dir = TestSupport.tempDir()
        let store = SaveStore(directory: dir)
        try store.write(sample())
        store.backup()
        try Data("{ not json".utf8).write(to: store.saveURL)
        let loaded = try #require(try store.load())
        #expect(loaded.spider.name == "Tessa")
        // The broken file is quarantined, not deleted.
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(files.contains { $0.hasPrefix("save.corrupted-") })
    }

    @Test func futureSchemaIsRejectedNotOverwritten() throws {
        let store = SaveStore(directory: TestSupport.tempDir())
        try store.write(sample())
        var obj = try JSONSerialization.jsonObject(with: Data(contentsOf: store.saveURL)) as! [String: Any]
        obj["schemaVersion"] = SaveData.currentSchemaVersion + 5
        try JSONSerialization.data(withJSONObject: obj).write(to: store.saveURL)
        #expect(throws: SaveStoreError.unsupportedFutureVersion(SaveData.currentSchemaVersion + 5)) { try store.load() }
    }

    @Test func migrationsRunInOrder() throws {
        // Simulates an old v0 file where the spider name lived at the top level.
        let dir = TestSupport.tempDir()
        let writer = SaveStore(directory: dir)
        try writer.write(sample())
        var obj = try JSONSerialization.jsonObject(with: Data(contentsOf: writer.saveURL)) as! [String: Any]
        obj["schemaVersion"] = 0
        var spider = obj["spider"] as! [String: Any]
        spider.removeValue(forKey: "name")
        obj["spider"] = spider
        obj["legacyName"] = "Vecchio"
        try JSONSerialization.data(withJSONObject: obj).write(to: writer.saveURL)

        let migration = SaveMigration(from: 0) { o in
            var sp = o["spider"] as! [String: Any]
            sp["name"] = o["legacyName"]
            o["spider"] = sp
            o.removeValue(forKey: "legacyName")
        }
        let store = SaveStore(directory: dir, migrations: [migration])
        let loaded = try #require(try store.load())
        #expect(loaded.spider.name == "Vecchio")
        #expect(loaded.schemaVersion == SaveData.currentSchemaVersion)
    }

    @Test func backupRotationKeepsNewest() throws {
        let store = SaveStore(directory: TestSupport.tempDir(), maxBackups: 3)
        try store.write(sample())
        for i in 0..<6 { store.backup(tag: "t\(i)") }
        #expect(store.backupFiles().count == 3)
    }

    @Test func settingsToleratesMissingKeys() throws {
        let json = #"{"soundEnabled": true, "spiderScale": 1.5}"#
        let s = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        #expect(s.soundEnabled)
        #expect(s.spiderScale == 1.5)
        #expect(s.insectsEnabled == AppSettings().insectsEnabled)
    }

    @Test func worldStateSurvivesRestart() throws {
        let dir = TestSupport.tempDir()
        let store = SaveStore(directory: dir)
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 30)
        w.rename("Aracne")
        w.markSessionEnd()
        try store.write(w.save)
        let reloaded = try #require(try store.load())
        let w2 = World(save: reloaded, terrain: TestSupport.terrain, seed: 1)
        #expect(w2.spider.name == "Aracne")
        #expect(abs(w2.spider.activeSeconds - w.spider.activeSeconds) < 1e-6)
        #expect(w2.body.position.distance(to: w.body.position) < 1e-6)
    }
}
