
import Foundation

struct PasswordItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    let id: UUID
    var title: String
    var username: String
    let keychainAccount: String

    init(
        id: UUID = UUID(),
        title: String,
        username: String,
        keychainAccount: String? = nil
    ) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = id
        self.title = trimmedTitle
        self.username = trimmedUsername
        self.keychainAccount = keychainAccount ?? Self.makeAccountKey(id: id)
    }

    static func makeAccountKey(id: UUID) -> String {
        "pw.\(id.uuidString.lowercased())"
    }

    enum ValidationError: LocalizedError, Equatable, Sendable {
        case emptyTitle
        case emptyPassword

        var errorDescription: String? {
            switch self {
            case .emptyTitle:
                "Bitte einen Titel eingeben."
            case .emptyPassword:
                "Bitte ein Passwort eingeben."
            }
        }
    }

    static func validateInput(title: String, password: String) throws {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            throw ValidationError.emptyTitle
        }
        guard !password.isEmpty else {
            throw ValidationError.emptyPassword
        }
    }
}
