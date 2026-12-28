import XCTest
import Foundation
@testable import SpokenNotes

final class ClipTests:XCTestCase {
    let at=Date(timeIntervalSince1970:1_800_000_001)
    func temporary(_ test:(Outbox)throws->Void)throws{
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:url)}
        try test(Outbox(directory:url))
    }
    func testEmptyAndTypedNotes()throws{
        try temporary{box in
            XCTAssertThrowsError(try box.type(" \n ",at:at))
            try box.type("The train comes out of the tunnel.",at:at)
            let notes=try box.recent()
            XCTAssertEqual(notes.count,1)
            XCTAssertEqual(notes.first?.date,at)
            XCTAssertEqual(notes.first?.audio,false)
        }
    }
    func testSilenceSavesNothing()throws{
        var output=[Request]()
        let gate=SoundGate(context:{""}){r,_ in output.append(r)}
        _=try gate.feed(Data(count:160000))
        try gate.stop()
        XCTAssertTrue(output.isEmpty)
    }
    func testCheckpointAndPause()throws{
        try temporary{box in
            let gate=SoundGate(context:{""},save:{try box.write($0,partial:$1)})
            gate.stamp={self.at}
            _=try gate.feed(Data(repeating:12,count:98560))
            XCTAssertTrue(try box.recent().isEmpty)
            let id=try XCTUnwrap(gate.id)
            let partial=box.directory.appendingPathComponent(id+".partial.wav")
            XCTAssertTrue(FileManager.default.fileExists(atPath:partial.path))
            try gate.stop()
            XCTAssertFalse(FileManager.default.fileExists(atPath:partial.path))
            let clip=try XCTUnwrap(box.recent().first)
            let data=try Data(contentsOf:clip.url)
            XCTAssertEqual(data.count,98560+44)
            XCTAssertEqual(data.prefix(4),Data("RIFF".utf8))
            XCTAssertEqual(data[8..<12],Data("WAVE".utf8))
            XCTAssertEqual(clip.id,id+".wav")
            try gate.stop()
            XCTAssertEqual(try box.recent().count,1)
        }
    }
    func testBadClipRefused()throws{
        try temporary{box in
            let bad=Request(op:"clip",id:"../invalid",pcm:Data(count:1024),context:"")
            XCTAssertThrowsError(try box.write(bad,partial:false))
            XCTAssertTrue(try box.recent().isEmpty)
        }
    }
    func testSustainedSoundSplitsAndSurvivesPause()throws{
        var sizes=[Int]()
        let gate=SoundGate(context:{""}){x,partial in if !partial{sizes.append(x.pcm.count)}}
        _=try gate.feed(Data(repeating:12,count:1459200))
        try gate.stop()
        XCTAssertEqual(sizes.count,2)
        XCTAssertEqual(sizes.first,1440000)
    }
}
