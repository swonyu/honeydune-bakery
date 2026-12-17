import SwiftUI
import XCTest
@testable import Honeydune

final class CorrespondenceTests: XCTestCase {
    func testAllNineLettersHaveTheirOwnEnclosureAndPostscript() {
        let guests = Regular.allCases
        XCTAssertEqual(guests.count, 9)
        for l in Language.allCases {
            let descriptions = guests.map { l($0.keepsake) }
            let replies = guests.map { l($0.postscript) }
            XCTAssertEqual(Set(descriptions).count, guests.count)
            XCTAssertEqual(Set(replies).count, guests.count)
            for guest in guests {
                XCTAssertGreaterThan(l(guest.keepsake).count, 6)
                XCTAssertGreaterThan(l(guest.postscript).count, 12)
                XCTAssertNotEqual(l(guest.note), l(guest.postscript))
            }
        }
    }

    @MainActor func testEveryKeepsakeIsDistinctAndInsideThePaper() throws {
        var pictures = Set<Data>()
        for friend in Regular.allCases {
            let picture = ImageRenderer(content: LetterTreasure(friend: friend).frame(width:160, height:120))
            picture.scale = 2
            let image = try XCTUnwrap(picture.uiImage)
            let png = try XCTUnwrap(image.pngData())
            XCTAssertTrue(pictures.insert(png).inserted)
            let source = try XCTUnwrap(image.cgImage)
            let width = source.width, height = source.height
            XCTAssertEqual(width,320)
            XCTAssertEqual(height,240)
            let bitmap = try XCTUnwrap(CGContext(data: nil, width:width,height:height,bitsPerComponent:8,
                bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            bitmap.draw(source, in: CGRect(x:0,y:0,width:width,height:height))
            let bytes = try XCTUnwrap(bitmap.data).assumingMemoryBound(to:UInt8.self)
            var painted = 0, edge = 0
            for row in 0..<height {
                for col in 0..<width where bytes[(row*width+col)*4+3] > 10 {
                    painted += 1
                    if row == 0 || col == 0 || row == height-1 || col == width-1 { edge += 1 }
                }
            }
            XCTAssertGreaterThan(painted,width*height/15, "Blank letter for \(friend)")
            XCTAssertEqual(edge,0, "Cropped drawing for \(friend)")
        }
        let sheet = VStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { column in
                        LetterTreasure(friend: Regular.allCases[row*3+column])
                            .frame(width:160, height:120)
                    }
                }
            }
        }.padding(14).background(Color.vanilla)
        let art = ImageRenderer(content: sheet)
        art.scale = 2
        let attachment = XCTAttachment(image: try XCTUnwrap(art.uiImage))
        attachment.name = "Enclosures"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
