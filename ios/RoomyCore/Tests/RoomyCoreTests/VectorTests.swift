import XCTest
@testable import RoomyCore

/// Runs the shared JSON vectors that Android's VectorTests.kt also runs, so both apps decide the same way.
final class VectorTests: XCTestCase {
    private func load(_ name: String) throws -> [String: Any] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }
    private func int64(_ v: Any?) -> Int64 { (v as! NSNumber).int64Value }
    private func double(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }

    func testScreenshotClassify() throws {
        for c in try load("screenshots")["classify"] as! [[String: Any]] {
            let text = c["text"] as! String
            XCTAssertEqual(ScreenshotRules.classify(text).rawValue, c["kind"] as! String, text)
        }
    }

    func testScreenshotExpiry() throws {
        for c in try load("screenshots")["expired"] as! [[String: Any]] {
            let kind = ScreenshotRules.Kind(rawValue: c["kind"] as! String)!
            XCTAssertEqual(ScreenshotRules.isExpired(kind, createdAt: int64(c["createdAt"]), now: int64(c["now"])),
                           c["expired"] as! Bool, "\(c)")
        }
    }

    func testCloudSavings() throws {
        for c in try load("cloud")["cases"] as! [[String: Any]] {
            let plans = (c["plans"] as! String) == "ICLOUD" ? CloudPlans.iCloud : CloudPlans.googleOne
            let got = CloudPlans.saving(usedBytes: int64(c["used"]), freedBytes: int64(c["freed"]), plans: plans)
            if let e = c["expected"] as? [String: Any] {
                let g = try XCTUnwrap(got, "\(c)")
                XCTAssertEqual(g.before.name, e["before"] as! String)
                XCTAssertEqual(g.after.name, e["after"] as! String)
                XCTAssertEqual(g.usdCentsPerYear, (e["centsPerYear"] as! NSNumber).intValue)
            } else {
                XCTAssertNil(got, "\(c)")
            }
        }
    }

    func testFormatBytes() throws {
        for c in try load("format")["cases"] as! [[String: Any]] {
            XCTAssertEqual(Format.bytes(int64(c["n"])), c["s"] as! String, "n=\(c["n"]!)")
        }
    }

    func testClustering() throws {
        for c in try load("clustering")["cases"] as! [[String: Any]] {
            let items = (c["items"] as! [[Any]]).map { Clusterable(id: $0[0] as! String, createdAt: int64($0[1])) }
            let pairs = Set((c["similar"] as! [[String]]).map { Set($0) })
            let got = clusterSimilar(items, maxGapSec: int64(c["maxGap"])) { pairs.contains([$0, $1]) }
            XCTAssertEqual(got, c["expected"] as! [[String]], c["name"] as! String)
        }
    }

    func testBestShot() throws {
        for c in try load("bestshot")["cases"] as! [[String: Any]] {
            let group = (c["group"] as! [[String: Any]]).map { p in
                BestShot.Candidate(
                    item: MediaItem(id: p["id"] as! String, kind: .photo, bytes: 1, createdAt: int64(p["t"]),
                                    width: (p["w"] as! NSNumber).intValue, height: (p["h"] as! NSNumber).intValue,
                                    isFavorite: p["favorite"] as? Bool ?? false),
                    signals: QualitySignals(sharpness: double(p["sharpness"])!, aesthetics: double(p["aesthetics"]),
                                            eyesOpen: double(p["eyes"])))
            }
            let r = BestShot.pick(group)
            XCTAssertEqual(r.keepId, c["keep"] as! String, c["name"] as! String)
            XCTAssertEqual(r.deleteIds, c["delete"] as! [String], c["name"] as! String)
        }
    }
}
