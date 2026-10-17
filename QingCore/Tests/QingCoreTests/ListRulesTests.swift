import Foundation
import Testing
@testable import QingCore

struct ListRulesTests {
    @Test(arguments: ["", "  ", "\n"])
    func blankNameIsRejected(_ input: String) {
        #expect(ListRules.name(from: input) == nil)
    }

    @Test func nameIsTrimmed() {
        #expect(ListRules.name(from: "  购物清单 ") == "购物清单")
    }

    @Test func nameIsCappedAtMaxLength() {
        let long = String(repeating: "长", count: ListRules.maxNameLength + 10)
        #expect(ListRules.name(from: long)?.count == ListRules.maxNameLength)
    }

    @Test func onlyUserListsAreEditable() {
        #expect(ListRules.isEditable(.user))
        #expect(!ListRules.isEditable(.inbox))
    }
}

struct ReorderTests {
    @Test func moveDownward() {
        // Moving "a" to after "c" (SwiftUI onMove semantics: destination is pre-removal index).
        #expect(Reorder.move(["a", "b", "c", "d"], from: IndexSet(integer: 0), to: 3) == ["b", "c", "a", "d"])
    }

    @Test func moveUpward() {
        #expect(Reorder.move(["a", "b", "c", "d"], from: IndexSet(integer: 3), to: 1) == ["a", "d", "b", "c"])
    }

    @Test func moveMultiple() {
        #expect(Reorder.move(["a", "b", "c", "d"], from: IndexSet([0, 2]), to: 4) == ["b", "d", "a", "c"])
    }

    @Test func moveToSamePlaceIsNoOp() {
        #expect(Reorder.move(["a", "b", "c"], from: IndexSet(integer: 1), to: 1) == ["a", "b", "c"])
    }
}

struct ListDeletionTests {
    let now = Date(timeIntervalSince1970: 1_000_000)
    let earlier = Date(timeIntervalSince1970: 500_000)

    @Test func deletingListTrashesItsTasksAndMarksThem() {
        let open = FakeTask(.open)
        let done = FakeTask(.completed)
        ListDeletion.trashTasks(of: [open, done], at: now)
        #expect(open.deletedAt == now && open.deletedWithList)
        #expect(done.deletedAt == now && done.deletedWithList)
        #expect(done.status == .completed)
    }

    @Test func alreadyTrashedTasksKeepTheirOwnDeletion() {
        let trashed = FakeTask(.open, deletedAt: earlier)
        ListDeletion.trashTasks(of: [trashed], at: now)
        #expect(trashed.deletedAt == earlier)
        #expect(!trashed.deletedWithList)
    }
}
