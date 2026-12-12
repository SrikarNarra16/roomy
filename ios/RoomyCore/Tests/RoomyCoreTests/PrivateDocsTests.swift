import XCTest
@testable import RoomyCore

/// Mirrors PrivateDocsTests.kt.
final class PrivateDocsTests: XCTestCase {
    func testCheckDigits() {
        XCTAssertTrue(PrivateDocs.verhoeff("234567890120"))
        XCTAssertFalse(PrivateDocs.verhoeff("234567890123"))
        XCTAssertTrue(PrivateDocs.luhn("4111111111111111"))
        XCTAssertFalse(PrivateDocs.luhn("4111111111111112"))
        XCTAssertFalse(PrivateDocs.luhn(""))
    }

    func testAadhaar() {
        XCTAssertEqual(PrivateDocs.classify("Government of India\nRavi Kumar\nDOB: 01/01/1990\nMale\n2345 6789 0120"), .aadhaar)
        XCTAssertEqual(PrivateDocs.classify("Aadhaar\nMera Aadhaar, Meri Pehchaan\nYear of Birth 1990"), .aadhaar)
        XCTAssertEqual(PrivateDocs.classify("Have you linked your Aadhaar with your PAN yet?"), .none, "one word")
        XCTAssertEqual(PrivateDocs.classify("Order 2345 6789 0123 placed\nDOB"), .none, "check digit fails")
    }

    func testPan() {
        XCTAssertEqual(PrivateDocs.classify("INCOME TAX DEPARTMENT\nGOVT. OF INDIA\nABCPE1234F\nRAVI KUMAR"), .pan)
        XCTAssertEqual(PrivateDocs.classify("Permanent Account Number Card\nABCPE1234F\nFather's Name"), .pan)
        XCTAssertEqual(PrivateDocs.classify("my pan is ABCPE1234F"), .none, "number alone")
    }

    func testPassportLicenceAndVoterId() {
        XCTAssertEqual(PrivateDocs.classify("REPUBLIC OF INDIA\nPassport No. Z1234567\nNationality INDIAN"), .passport)
        XCTAssertEqual(PrivateDocs.classify("some text\nP<INDKUMAR<<RAVI<<<<<<<<<"), .passport)
        XCTAssertEqual(PrivateDocs.classify("Don't forget your passport tomorrow"), .none)
        XCTAssertEqual(PrivateDocs.classify("Indian Union Driving Licence\nDL No TS09 20190001234\nValid Till 2039"), .drivingLicence)
        XCTAssertEqual(PrivateDocs.classify("ELECTION COMMISSION OF INDIA\nElector's Name: Ravi\nFather's Name: Suresh"), .voterId)
        XCTAssertEqual(PrivateDocs.classify("Elector Photo Identity Card"), .voterId)
        XCTAssertEqual(PrivateDocs.classify("Election Commission of India announces poll dates"), .none, "news")
    }

    func testBankCardsAndDetails() {
        XCTAssertEqual(PrivateDocs.classify("HDFC BANK\n4111 1111 1111 1111\nVALID THRU 12/29\nVISA"), .bankCard)
        XCTAssertEqual(PrivateDocs.classify("This card is the property of State Bank of India\nAuthorised Signature"), .bankCard)
        XCTAssertEqual(PrivateDocs.classify("XXXX XXXX XXXX 1111 debit"), .none, "masked number")
        XCTAssertEqual(PrivateDocs.classify("Order 4111 1111 1111 1112 valid thru"), .none, "fails Luhn")
        XCTAssertEqual(PrivateDocs.classify("Account No: 50100123456789\nIFSC: HDFC0001234\nBranch: Madhapur"), .bankDetails)
        XCTAssertEqual(PrivateDocs.classify("What is an IFSC code?"), .none)
    }

    func testEverydayTextIsNotPrivate() {
        for t in ["", "Good morning", "Meeting at 4 pm, room 2", "Your OTP is 482913", "Happy birthday Ravi!"] {
            XCTAssertEqual(PrivateDocs.classify(t), .none, t)
        }
    }

    func testIdsAreNewestFirstAndSkipWhatThePersonKept() {
        func p(_ id: String, _ at: Int64, hidden: Bool = false) -> MediaItem {
            MediaItem(id: id, kind: .photo, bytes: 1000, createdAt: at, isHidden: hidden)
        }
        let items = [p("a", 100), p("b", 300), p("c", 200), p("d", 400), p("e", 500, hidden: true)]
        let kinds: [String: PrivateDocs.Kind] = ["a": .pan, "b": .aadhaar, "c": .none, "d": .bankCard, "e": .pan]
        XCTAssertEqual(PrivateDocs.ids(items, kinds: kinds, notPrivate: ["d"]), ["b", "a"])
        XCTAssertEqual(PrivateDocs.label(.aadhaar), "Aadhaar")
    }
}
