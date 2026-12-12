package app.roomy.core

import kotlin.test.*

class PrivateDocsTests {

    @Test fun checkDigits() {
        assertTrue(PrivateDocs.verhoeff("234567890120"))
        assertFalse(PrivateDocs.verhoeff("234567890123"))
        assertTrue(PrivateDocs.luhn("4111111111111111"))
        assertFalse(PrivateDocs.luhn("4111111111111112"))
        assertFalse(PrivateDocs.luhn(""))
    }

    @Test fun aadhaar() {
        assertEquals(PrivateDocs.Kind.AADHAAR, PrivateDocs.classify("Government of India\nRavi Kumar\nDOB: 01/01/1990\nMale\n2345 6789 0120"))
        assertEquals(PrivateDocs.Kind.AADHAAR, PrivateDocs.classify("Aadhaar\nMera Aadhaar, Meri Pehchaan\nYear of Birth 1990"))
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("Have you linked your Aadhaar with your PAN yet?"), "one word")
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("Order 2345 6789 0123 placed\nDOB"), "check digit fails")
    }

    @Test fun pan() {
        assertEquals(PrivateDocs.Kind.PAN, PrivateDocs.classify("INCOME TAX DEPARTMENT\nGOVT. OF INDIA\nABCPE1234F\nRAVI KUMAR"))
        assertEquals(PrivateDocs.Kind.PAN, PrivateDocs.classify("Permanent Account Number Card\nABCPE1234F\nFather's Name"))
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("my pan is ABCPE1234F"), "number alone")
    }

    @Test fun passportLicenceAndVoterId() {
        assertEquals(PrivateDocs.Kind.PASSPORT, PrivateDocs.classify("REPUBLIC OF INDIA\nPassport No. Z1234567\nNationality INDIAN"))
        assertEquals(PrivateDocs.Kind.PASSPORT, PrivateDocs.classify("some text\nP<INDKUMAR<<RAVI<<<<<<<<<"))
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("Don't forget your passport tomorrow"))
        assertEquals(PrivateDocs.Kind.DRIVING_LICENCE, PrivateDocs.classify("Indian Union Driving Licence\nDL No TS09 20190001234\nValid Till 2039"))
        assertEquals(PrivateDocs.Kind.VOTER_ID, PrivateDocs.classify("ELECTION COMMISSION OF INDIA\nElector's Name: Ravi\nFather's Name: Suresh"))
        assertEquals(PrivateDocs.Kind.VOTER_ID, PrivateDocs.classify("Elector Photo Identity Card"))
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("Election Commission of India announces poll dates"), "news")
    }

    @Test fun bankCardsAndDetails() {
        assertEquals(PrivateDocs.Kind.BANK_CARD, PrivateDocs.classify("HDFC BANK\n4111 1111 1111 1111\nVALID THRU 12/29\nVISA"))
        assertEquals(PrivateDocs.Kind.BANK_CARD, PrivateDocs.classify("This card is the property of State Bank of India\nAuthorised Signature"))
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("XXXX XXXX XXXX 1111 debit"), "masked number")
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("Order 4111 1111 1111 1112 valid thru"), "fails Luhn")
        assertEquals(PrivateDocs.Kind.BANK_DETAILS, PrivateDocs.classify("Account No: 50100123456789\nIFSC: HDFC0001234\nBranch: Madhapur"))
        assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify("What is an IFSC code?"))
    }

    @Test fun everydayTextIsNotPrivate() {
        for (t in listOf("", "Good morning", "Meeting at 4 pm, room 2", "Your OTP is 482913", "Happy birthday Ravi!"))
            assertEquals(PrivateDocs.Kind.NONE, PrivateDocs.classify(t), t)
    }

    @Test fun idsAreNewestFirstAndSkipWhatThePersonKept() {
        fun p(id: String, at: Long, hidden: Boolean = false) =
            MediaItem(id, MediaItem.Kind.PHOTO, 1000, at, isHidden = hidden)
        val items = listOf(p("a", 100), p("b", 300), p("c", 200), p("d", 400), p("e", 500, hidden = true))
        val kinds = mapOf("a" to PrivateDocs.Kind.PAN, "b" to PrivateDocs.Kind.AADHAAR, "c" to PrivateDocs.Kind.NONE,
                          "d" to PrivateDocs.Kind.BANK_CARD, "e" to PrivateDocs.Kind.PAN)
        assertEquals(listOf("b", "a"), PrivateDocs.ids(items, kinds, notPrivate = setOf("d")))
        assertEquals("Aadhaar", PrivateDocs.label(PrivateDocs.Kind.AADHAAR))
    }
}
