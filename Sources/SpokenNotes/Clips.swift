import Foundation

struct Request {
    let op: String
    let id: String
    let pcm: Data
    let context: String
}
enum Problem: Error { case storage, audio }

func newID(_ date: Date) -> String {
    let random = UUID().uuidString.replacingOccurrences(of:"-",with:"").lowercased().prefix(12)
    return "\(Int64(date.timeIntervalSince1970 * 1000))_\(random)"
}

struct Clip: Identifiable {
    let url: URL
    let date: Date
    let preview: String
    var id: String { url.lastPathComponent }
    var audio: Bool { url.pathExtension == "wav" }
}

struct Outbox {
    static let root = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Spoken Notes Local/Clips", isDirectory:true)
    let directory: URL
    init(directory: URL = Self.root) { self.directory = directory }

    func prepare() throws {
        try FileManager.default.createDirectory(at:directory, withIntermediateDirectories:true,
                                                attributes:[.posixPermissions:0o700])
        guard try directory.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink != true else { throw Problem.storage }
    }
    private func write(_ data: Data, to url: URL) throws {
        try prepare()
        try data.write(to:url, options:.atomic)
        try FileManager.default.setAttributes([.posixPermissions:0o600], ofItemAtPath:url.path)
    }
    func type(_ text: String, at: Date) throws {
        let clean = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !clean.isEmpty else { throw Problem.storage }
        try write(Data(clean.utf8), to:directory.appendingPathComponent(newID(at)+".txt"))
    }
    func write(_ item: Request, partial: Bool) throws {
        guard item.id.range(of:#"^[0-9]{13}_[a-f0-9]{12}$"#,options:.regularExpression) != nil,
              !item.pcm.isEmpty, item.pcm.count.isMultiple(of:2), item.pcm.count <= 1_440_000 else { throw Problem.audio }
        var wave=Data()
        func put(_ value: String){wave.append(contentsOf:value.utf8)}
        func num<T:FixedWidthInteger>(_ value:T){withUnsafeBytes(of:value.littleEndian){wave.append(contentsOf:$0)}}
        put("RIFF");num(UInt32(item.pcm.count+36));put("WAVEfmt ");num(UInt32(16))
        num(UInt16(1));num(UInt16(1));num(UInt32(16_000));num(UInt32(32_000))
        num(UInt16(2));num(UInt16(16));put("data");num(UInt32(item.pcm.count));wave.append(item.pcm)
        let checkpoint=directory.appendingPathComponent(item.id+".partial.wav")
        let final=directory.appendingPathComponent(item.id+".wav")
        try write(wave,to:partial ? checkpoint : final)
        if !partial && FileManager.default.fileExists(atPath:checkpoint.path) {
            try FileManager.default.removeItem(at:checkpoint)
        }
    }
    func recent() throws -> [Clip] {
        try prepare()
        let files=try FileManager.default.contentsOfDirectory(at:directory, includingPropertiesForKeys:[.isSymbolicLinkKey])
        return files.sorted{$0.lastPathComponent > $1.lastPathComponent}.compactMap { url in
            let name=url.lastPathComponent
            guard name.range(of:#"^[0-9]{13}_[a-f0-9]{12}\.(wav|txt)$"#,options:.regularExpression) != nil,
                  (try? url.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink) != true,
                  let milli=Double(name.prefix(13)) else { return nil }
            let preview = url.pathExtension == "txt" ? (try? String(contentsOf:url, encoding:.utf8)) ?? "Unreadable note" : "Voice clip"
            return Clip(url:url,date:Date(timeIntervalSince1970:milli/1000),preview:preview)
        }
    }
}
