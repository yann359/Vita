import Foundation
import CryptoKit

private func digest(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

struct Envelope: Codable {
    let version: Int
    let bytes: Data
    let checksum: String

    static func wrap<T: Encodable>(_ object: T, version: Int = 1) throws -> Data {
        let bytes = try JSONEncoder().encode(object)
        return try JSONEncoder().encode(Envelope(version: version, bytes: bytes, checksum: digest(bytes)))
    }
    static func read<T: Decodable>(_ data: Data, as type: T.Type) throws -> T {
        let box = try JSONDecoder().decode(Self.self, from: data)
        guard box.version == 1 else { throw VitaError("版本不兼容，请保留文件并更新 Vita。") }
        guard digest(box.bytes) == box.checksum else { throw VitaError("校验失败，文件可能已损坏。") }
        return try JSONDecoder().decode(type, from: box.bytes)
    }
}
private struct Archive: Codable {
    var journal: Journal
    var photos: [String:Data]
}
struct Vault {
    var root: URL
    private let fm = FileManager.default
    private var db: URL { root.appendingPathComponent("journal.vita") }
    private var media: URL { root.appendingPathComponent("Photos") }
    private var snapshots: URL { root.appendingPathComponent("Snapshots") }

    private func write(_ data: Data, to url: URL) throws {
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }
    func open() throws -> Journal {
        // Only a genuinely absent app directory permits first launch.
        let parent = root.deletingLastPathComponent()
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        if try !fm.contentsOfDirectory(atPath: parent.path).contains(root.lastPathComponent) {
            try fm.createDirectory(at: root, withIntermediateDirectories: false)
            var directory = root
            var attrs = URLResourceValues()
            attrs.isExcludedFromBackup = true
            try directory.setResourceValues(attrs)
            try save(Journal())
        }
        let raw = try Data(contentsOf: db)
        let version = try JSONDecoder().decode(Envelope.self, from: raw).version
        if version == 0 {
            // Legacy v0 had meals only, with a checksum. Never infer a schema from a decode error.
            let old = try JSONDecoder().decode(Envelope.self, from: raw)
            guard digest(old.bytes) == old.checksum else { throw VitaError("旧数据校验失败") }
            let meals = try JSONDecoder().decode([Meal].self, from: old.bytes)
            let migrated = Journal(meals: meals)
            try migrated.validate()
            try write(raw, to: root.appendingPathComponent("pre-v1-\(UUID()).vita"))
            try save(migrated)
        }
        let result = try Envelope.read(Data(contentsOf: db), as: Journal.self)
        try result.validate()
        return result
    }
    func save(_ journal: Journal) throws {
        try journal.validate()
        try write(Envelope.wrap(journal), to: db)
    }
    func removeUnusedPhotos(previous: Journal, current: Journal) {
        // Only remove media referenced by the previous committed state, after commit.
        // Recovery copies contain their own bytes. Never enumerate/delete unknown files.
        let unused = Set(previous.meals.compactMap(\.photo)).subtracting(current.meals.compactMap(\.photo))
        for key in unused where key.count == 64 && key.allSatisfy(\.isHexDigit) {
            try? fm.removeItem(at: media.appendingPathComponent(key))
        }
    }
    func addPhoto(_ bytes: Data) throws -> String {
        let name = digest(bytes)
        try fm.createDirectory(at: media, withIntermediateDirectories: true)
        try write(bytes, to: media.appendingPathComponent(name))
        return name
    }
    func photo(_ name: String) throws -> Data {
        guard name.count == 64, name.allSatisfy(\.isHexDigit) else { throw VitaError("照片编号无效") }
        let bytes = try Data(contentsOf: media.appendingPathComponent(name))
        guard digest(bytes) == name else { throw VitaError("照片已损坏") }
        return bytes
    }
    func backup(_ journal: Journal) throws -> Data {
        var photos = [String:Data]()
        for name in Set(journal.meals.compactMap(\.photo)) { photos[name] = try photo(name) }
        return try Envelope.wrap(Archive(journal: journal, photos: photos))
    }
    func copies() throws -> [URL] {
        try fm.createDirectory(at: snapshots, withIntermediateDirectories: true)
        return try fm.contentsOfDirectory(at: snapshots, includingPropertiesForKeys: nil)
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
    func restore(_ bytes: Data, current: Journal) throws -> Journal {
        let data = try Envelope.read(bytes, as: Archive.self)
        try data.journal.validate()
        guard Set(data.journal.meals.compactMap(\.photo)) == Set(data.photos.keys),
              data.photos.allSatisfy({ digest($0.value) == $0.key }) else { throw VitaError("照片校验失败") }
        _ = try copies()
        let stamp = Date().ISO8601Format().replacingOccurrences(of: ":", with: "-")
        let copy = snapshots.appendingPathComponent("\(stamp)_\(UUID()).vitabackup")
        let before = try backup(current)
        try write(before, to: copy)
        guard try Data(contentsOf: copy) == before else { throw VitaError("无法保存恢复前副本") }
        for bytes in data.photos.values { _ = try addPhoto(bytes) }
        try save(data.journal)
        removeUnusedPhotos(previous:current,current:data.journal)
        return data.journal
    }
}
extension Journal {
    var csv: Data {
        func quote(_ s: String) -> String {
            let safe = ("=+-@\t\r".contains(s.first ?? " ") ? "'" : "") + s
            return "\"" + safe.replacingOccurrences(of:"\"", with:"\"\"") + "\""
        }
        let nutrients = Nutrient.all
        var rows = [["时间","类别","名称","重量(g)","来源","饮水(ml)","体重(kg)"] + nutrients.map { $0.name + "(\($0.unit))" }]
        for meal in meals {
            for p in meal.items {
                rows.append([meal.date.ISO8601Format(),meal.slot,p.title,String(p.grams),p.food.id,"",""] +
                            nutrients.map { n in p.amount(n.id).map { String($0) } ?? "" })
            }
        }
        for (name,list) in [("饮水",water),("体重",weights)] {
            for r in list {
                rows.append([r.date.ISO8601Format(),name,"","","",name == "饮水" ? String(r.value) : "",
                             name == "体重" ? String(r.value) : ""] + Array(repeating:"", count:nutrients.count))
            }
        }
        return Data(("\u{feff}" + rows.map { $0.map(quote).joined(separator:",") }.joined(separator:"\r\n")).utf8)
    }
}
