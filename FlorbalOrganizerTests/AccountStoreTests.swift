import Foundation
import SwiftData
import Testing
@testable import FlorbalOrganizer

@MainActor
struct AccountStoreTests {
    // The container must outlive its context; a context of a released container traps in SwiftData.
    private let container = AppSchema.makeContainer(inMemory: true)

    private func makeContext() -> ModelContext {
        container.mainContext
    }

    @Test func savingWithoutLinkCreatesSingleAccount() throws {
        let context = makeContext()
        AccountStore.save(name: "  Milan  ", photoData: nil, link: .none, in: context)

        let accounts = try context.fetch(FetchDescriptor<UserAccount>())
        #expect(accounts.count == 1)
        #expect(accounts[0].name == "Milan")
        #expect(accounts[0].linkedPlayerID == nil)
        #expect(try context.fetch(FetchDescriptor<Player>()).isEmpty)
    }

    @Test func createNewLinkAddsPlayerWithSameName() throws {
        let context = makeContext()
        let account = AccountStore.save(name: "Eva", photoData: nil, link: .createNew, in: context)

        let players = try context.fetch(FetchDescriptor<Player>())
        #expect(players.count == 1)
        #expect(players[0].name == "Eva")
        #expect(players[0].skills == .defaultForNewPlayer)
        #expect(account.linkedPlayerID == players[0].id)
        #expect(players[0].avatarLook == .random)
    }

    @Test func createNewUsesChosenIDAndAvatarLook() throws {
        let context = makeContext()
        let id = UUID()
        AccountStore.save(name: "Tomáš", photoData: nil, link: .createNew, newPlayerID: id, newPlayerLook: .masculine, in: context)

        let player = try #require(try context.fetch(FetchDescriptor<Player>()).first)
        #expect(player.id == id)
        #expect(player.avatarSeed == id.uuidString)
        #expect(player.avatarLook == .masculine)
    }

    @Test func savingAgainUpdatesExistingAccount() throws {
        let context = makeContext()
        let player = Player(name: "Petr")
        context.insert(player)
        AccountStore.save(name: "Petr", photoData: nil, link: .none, in: context)
        AccountStore.save(name: "Petr K.", photoData: nil, link: .existing(player.id), in: context)

        let accounts = try context.fetch(FetchDescriptor<UserAccount>())
        #expect(accounts.count == 1)
        #expect(accounts[0].name == "Petr K.")
        #expect(accounts[0].linkedPlayerID == player.id)
        #expect(AccountStore.current(in: context)?.name == "Petr K.")
    }
}
