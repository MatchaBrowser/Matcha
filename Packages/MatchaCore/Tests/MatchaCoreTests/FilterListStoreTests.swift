import Foundation
@testable import MatchaCore
import Synchronization
import Testing

struct FilterListStoreTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent("FilterLists-\(UUID().uuidString)")

    private func store(
        answering status: Int,
        _ text: String = "",
        asked: @escaping @Sendable (URLRequest) -> Void = { _ in },
    ) -> FilterListStore {
        var store = FilterListStore(directory: directory)
        store.lists = Array(FilterList.all.prefix(1))
        store.load = { request in
            asked(request)
            return (
                Data(text.utf8),
                request.url.flatMap { HTTPURLResponse(url: $0, statusCode: status, httpVersion: nil, headerFields: nil) },
            )
        }
        return store
    }

    @Test func `a list is downloaded, then asked again when it is old`() async {
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(await store(answering: 200, "! Title\n||ads.test^").refresh())
        let saved = await store(answering: 200).saved()
        #expect(saved.map(\.text) == [Data("! Title\n||ads.test^".utf8)])
        #expect(saved.first?.list.identifier == "easylist")

        let requests = Mutex<[URLRequest]>([])
        let old = store(answering: 304) { request in requests.withLock { $0.append(request) } }
        #expect(await !old.refresh())
        #expect(requests.withLock(\.count) == 0)
        let later = Date.now.addingTimeInterval(13 * 3600)
        #expect(await !old.refresh(now: later))
        #expect(await !old.refresh(now: later))
        #expect(requests.withLock(\.count) == 1)
        let header = requests.withLock { $0.first?.value(forHTTPHeaderField: "If-Modified-Since") }
        #expect(header?.wholeMatch(of: /\w{3}, \d\d \w{3} \d{4} \d\d:\d\d:\d\d GMT/) != nil, "\(header ?? "")")
    }

    @Test(arguments: [(404, "! Title"), (200, "<html>Wi-Fi</html>"), (200, "")])
    func `another answer leaves the list as it was`(status: Int, text: String) async {
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(await store(answering: 200, "! Title").refresh())
        #expect(await !store(answering: status, text).refresh(now: .now.addingTimeInterval(13 * 3600)))
        #expect(await store(answering: 200).saved().map(\.text) == [Data("! Title".utf8)])
    }

    @Test func `each list has its own identifier and a secure address`() {
        #expect(Set(FilterList.all.map(\.identifier)).count == FilterList.all.count)
        #expect(FilterList.all.allSatisfy { $0.address.hasPrefix("https://") && $0.homepage.hasPrefix("https://") })
    }
}
