import XCTest
@testable import AirDanger

final class MessageTextTests: XCTestCase {
    func testAMessageIsOneLineWithoutItsLeadingSymbols() {
        let texts = [
            ("🚀 Швидкісна ціль на Київ", "Швидкісна ціль на Київ"),
            ("⚠️❗️ — 2 цілі", "2 цілі"),
            ("Ціль на Київ! 🚀 Укриття.", "Ціль на Київ! 🚀 Укриття."),
            ("  Ціль\n\nна \t Київ \n", "Ціль на Київ"),
            ("🚀 ❗️\n", ""),
        ]
        for (message, shown) in texts {
            XCTAssertEqual(message.messageText, shown, message)
        }
    }
}
