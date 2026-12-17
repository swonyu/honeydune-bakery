import XCTest
import UIKit
@testable import Honeydune

final class IslandAlbumTests: XCTestCase {
    @MainActor func testIslandPrintGrowsWithTheBakeryInBothLanguages() throws {
        for l in Language.allCases {
            var b = Bakery(now:100, seed:43)
            XCTAssertTrue(b.rename(l("Window of Wisteria","مخبز شروق الشمس")))
            b.unlocked = 6
            for n in 2...5 {
                b.branches = n
                for shop in District.allCases.prefix(n) {
                    b.localServed[shop.id] = shop.servingGoal
                    b.street?.layouts[shop.id] = Storefront(left: OutdoorItem.allCases[shop.id],
                        right: OutdoorItem.allCases[shop.id+2], friend: Regular.allCases[shop.id+1])
                }
                b.served = b.localServed.reduce(0,+)
                let before = b
                let album = IslandAlbum(b,language:l)
                XCTAssertEqual(album.shops.count,n)
                XCTAssertEqual(album.shops.map(\.site),Array(District.allCases.prefix(n)))
                XCTAssertEqual(album.orders,b.served)
                XCTAssertEqual(album.name,b.bakeryName(l))
                XCTAssertTrue(album.alt.contains(l.number(b.served)))
                for site in District.allCases {
                    XCTAssertEqual(album.alt.contains(l(site.name)),site.id<n)
                }
                for photo in album.shops {
                    XCTAssertEqual(photo.layout, b.shopfront(photo.site))
                    XCTAssertEqual(photo.stars,b.stars(at: photo.site).count)
                    XCTAssertEqual(photo.language,l)
                }
                let picture = try XCTUnwrap(Postcard(scene: .island(album), l:l).render())
                XCTAssertEqual(picture.cgImage?.width,1170)
                try checkPaperEdges(picture)
                XCTAssertGreaterThan(picture.size.height,295)
                XCTAssertLessThan(picture.size.height,820)
                let attachment = XCTAttachment(image: picture)
                attachment.name = "Collection \(n) \(l.rawValue)"
                attachment.lifetime = .keepAlways
                add(attachment)
                XCTAssertEqual(b,before)
                let name = album.name
                b.rename("Another bakery")
                XCTAssertEqual(album.name,name)
                b = before
            }
        }
    }
}

/// All edges of an opaque print should contain cream paper. A transparent
/// pixel that became black in the exported image is visible against the wood.
func checkPaperEdges(_ image: UIImage, file:StaticString = #filePath,line:UInt = #line) throws {
    let source = try XCTUnwrap(image.cgImage)
    let w = source.width, h = source.height
    let bitmap = try XCTUnwrap(CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
        space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
    bitmap.draw(source,in:CGRect(x:0,y:0,width:w,height:h))
    let bytes = try XCTUnwrap(bitmap.data).assumingMemoryBound(to:UInt8.self)
    var missing = 0
    for row in [0,1,h-2,h-1] {
        for col in stride(from:0,to:w,by:3) where bytes[(row*w+col)*4] < 225 { missing += 1 }
    }
    for col in [0,1,w-2,w-1] {
        for row in stride(from:0,to:h,by:3) where bytes[(row*w+col)*4] < 225 { missing += 1 }
    }
    XCTAssertEqual(missing,0,"Edges on \(w) × \(h) print",file:file,line:line)
}
