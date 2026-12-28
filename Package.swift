// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "SpokenNotes", platforms: [.macOS(.v14)],
    targets: [.executableTarget(name: "SpokenNotes"),
              .testTarget(name:"SpokenNotesTests", dependencies:["SpokenNotes"])])
