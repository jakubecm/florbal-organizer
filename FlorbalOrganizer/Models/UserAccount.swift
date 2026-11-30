import Foundation
import SwiftData

/// The local organizer account. There is at most one; its existence means onboarding is done.
@Model
final class UserAccount {
    var name: String
    @Attribute(.externalStorage) var photoData: Data?
    var linkedPlayerID: UUID?
    var createdAt: Date

    init(name: String, photoData: Data? = nil, linkedPlayerID: UUID? = nil, createdAt: Date = .now) {
        self.name = name
        self.photoData = photoData
        self.linkedPlayerID = linkedPlayerID
        self.createdAt = createdAt
    }
}
