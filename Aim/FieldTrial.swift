import Foundation
import CoreGraphics

// Immutable report for one manual exposure. Optional fields also let saved
// reports from the former automatic test open in the same library.
struct FieldTrial: Codable {
    struct Card: Codable {
        let title: String
        let window: CGRect
        let score: Float?
        var view:LocalView.Record?
        var reason:String?
        var subjects:[String]?
        var previewType:String?
    }
    struct Origin: Codable {
        let mode:String
        var model:String?, effort:String?, focus:String?
    }
    struct Scene: Codable {
        let ultraWide:Bool
        let span, aspect:CGFloat
    }
    struct Shutter: Codable {
        let lens:String
        let deviceZoom, equivalentZoom:Double
        let shutterTime:Date
        var requestedDeviceZoom:Double?, actualCropWidth:Double?
        var viewError:LocalView.PoseError?
        var pitch, rollDegrees:Double?
    }
    struct Photo: Codable {
        let file: String, lens: String
        let deviceZoom: Double, equivalentZoom: Double
        let shutterTime: Date
        var savedToAlbum: Bool?
        var requestedDeviceZoom: Double?, actualCropWidth: Double?
        var viewError:LocalView.PoseError?
        var pitch, rollDegrees:Double?

        init(file:String,shutter:Shutter,savedToAlbum:Bool) {
            self.file=file; lens=shutter.lens
            deviceZoom=shutter.deviceZoom; equivalentZoom=shutter.equivalentZoom
            shutterTime=shutter.shutterTime; self.savedToAlbum=savedToAlbum
            requestedDeviceZoom=shutter.requestedDeviceZoom; actualCropWidth=shutter.actualCropWidth
            viewError=shutter.viewError; pitch=shutter.pitch; rollDegrees=shutter.rollDegrees
        }
    }
    struct Event: Codable { let seconds: Double, message: String }
    struct FinalGateSample: Codable {
        let seconds: Double
        let cameraWaits: [CameraWait]
        let backgroundEvidence: ShotPlan.Evidence, backgroundScore: Double?
        let ready: Bool
        var viewError:LocalView.PoseError?

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy:CodingKeys.self)
            try c.encode(seconds,forKey:.seconds)
            try c.encode(cameraWaits,forKey:.cameraWaits)
            try c.encode(backgroundEvidence,forKey:.backgroundEvidence)
            try c.encode(backgroundScore,forKey:.backgroundScore) // null means unmeasurable, not zero correlation
            try c.encode(ready,forKey:.ready)
            try c.encodeIfPresent(viewError,forKey:.viewError)
        }
    }

    var id: UUID
    let started: Date
    let requestedRank: Int, tapped: Bool
    var cards:[Card]?, baseline:Photo?, final:Photo?
    var origin:Origin?, scene:Scene?, guidanceSeconds:Double?
    var events:[Event]?, finalGateSamples:[FinalGateSample]?
    var guideAtTap:Observation?
    var sortTime:Date {final?.shutterTime ?? started}
    var title:String {
        guard requestedRank>0,let cards,cards.indices.contains(requestedRank-1) else {return "拍摄记录"}
        return cards[requestedRank-1].title
    }
    struct Observation:Codable {
        let seconds:Double
        let state:String
        let suggestion, detail:String?
        let cameraWaits:[CameraWait]
        let viewError:LocalView.PoseError?
    }
    static let previewFile = "recommendation.jpg"
    static let sceneFile = "scene.jpg"

    func write(in folder: URL) throws {
        let encoder = JSONEncoder()
        let iso=ISO8601DateFormatter()
        iso.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
        encoder.dateEncodingStrategy = .custom { date,encoder in
            var value=encoder.singleValueContainer()
            try value.encode(iso.string(from:date))
        }
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: folder.appendingPathComponent("result.json"), options: .atomic)
    }
    static func read(in folder: URL) throws -> FieldTrial {
        let decoder=JSONDecoder(), precise=ISO8601DateFormatter(), legacy=ISO8601DateFormatter()
        precise.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
        decoder.dateDecodingStrategy = .custom { decoder in
            let value=try decoder.singleValueContainer(), text=try value.decode(String.self)
            guard let date=precise.date(from:text) ?? legacy.date(from:text) else {
                throw DecodingError.dataCorruptedError(in:value,debugDescription:"Invalid capture date")
            }
            return date
        }
        return try decoder.decode(Self.self, from: Data(contentsOf: folder.appendingPathComponent("result.json")))
    }
    // Foundation creates a ZIP representation of a directory for the duration of the accessor.
    static func archive(_ folder: URL, to zip: URL) throws {
        var coordination: NSError?, copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt:folder,options:.forUploading,error:&coordination) { item in
            do {try FileManager.default.copyItem(at:item,to:zip)} catch {copyError = error}
        }
        if let error = copyError ?? coordination {throw error}
    }
}

// Accessed on one file queue. Publish a complete group before rotating old ones.
struct FieldLibrary {
    static let limit=10
    private static let stagingPrefix=".aim-recording-"
    let root:URL
    private let files=FileManager.default

    func folder(_ id:UUID)->URL {root.appendingPathComponent(id.uuidString,isDirectory:true)}
    func groups() throws -> [FieldTrial] {
        guard files.fileExists(atPath:root.path) else {return []}
        return try files.contentsOfDirectory(at:root,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)
            .compactMap {url in
                guard let id=UUID(uuidString:url.lastPathComponent),let record=try? FieldTrial.read(in:url),record.id==id else {return nil}
                return record
            }
            .sorted {
                if $0.sortTime != $1.sortTime {return $0.sortTime > $1.sortTime}
                return $0.id.uuidString > $1.id.uuidString
            }
    }
    func trim() throws -> [FieldTrial] {
        let all=try groups()
        for old in all.dropFirst(Self.limit) {try delete(old.id)}
        return Array(all.prefix(Self.limit))
    }
    func restore() throws -> [FieldTrial] {
        if files.fileExists(atPath:root.path) {
            for url in try files.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)
            where url.lastPathComponent.hasPrefix(Self.stagingPrefix) &&
                  UUID(uuidString:String(url.lastPathComponent.dropFirst(Self.stagingPrefix.count))) != nil {
                try files.removeItem(at:url)
            }
        }
        return try trim()
    }
    func save(_ record:FieldTrial,scene:Data,preview:Data,photo:Data) throws -> [FieldTrial] {
        guard let final=record.final, final.file.hasPrefix("final."), Self.photoName(final.file),
              record.scene != nil, !scene.isEmpty,!preview.isEmpty,!photo.isEmpty else {
            throw CocoaError(.fileWriteUnknown)
        }
        try files.createDirectory(at:root,withIntermediateDirectories:true)
        let stage=root.appendingPathComponent(Self.stagingPrefix+record.id.uuidString,isDirectory:true)
        try files.createDirectory(at:stage,withIntermediateDirectories:false)
        defer {try? files.removeItem(at:stage)}
        try scene.write(to:stage.appendingPathComponent(FieldTrial.sceneFile))
        try preview.write(to:stage.appendingPathComponent(FieldTrial.previewFile))
        try photo.write(to:stage.appendingPathComponent(final.file))
        try record.write(in:stage)
        try files.moveItem(at:stage,to:folder(record.id))
        do {return try trim()}
        catch {try? delete(record.id);throw error}
    }
    func delete(_ id:UUID) throws {try files.removeItem(at:folder(id))}
    func deleteAll() throws {
        // This root contains only Aim's test records. Album assets and
        // previously shared ZIPs are separate copies outside the library.
        if files.fileExists(atPath:root.path) {try files.removeItem(at:root)}
    }
    static func photoName(_ name:String)->Bool {
        let parts=name.split(separator:".",omittingEmptySubsequences:false)
        return parts.count==2 && ["baseline","final"].contains(parts[0]) &&
            !parts[1].isEmpty && parts[1].utf8.allSatisfy{ (48...57).contains($0) || (97...122).contains($0) }
    }
}
