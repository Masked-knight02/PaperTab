import Foundation

struct PaperTask: Codable, Identifiable {
    var id: String = UUID().uuidString
    var text: String
    var done = false
    var star = false
    var doneAt: Double?
    var plan: String?

    private enum CodingKeys: String, CodingKey { case id, text, done, star, doneAt, plan }

    init(text: String, star: Bool = false, doneAt: Date? = nil, plan: String? = nil) {
        self.text = text
        self.star = star
        self.done = doneAt != nil
        self.doneAt = doneAt.map { $0.timeIntervalSince1970 * 1_000 }
        self.plan = plan
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        text = try values.decode(String.self, forKey: .text)
        done = try values.decodeIfPresent(Bool.self, forKey: .done) ?? false
        star = try values.decodeIfPresent(Bool.self, forKey: .star) ?? false
        doneAt = try values.decodeIfPresent(Double.self, forKey: .doneAt)
        plan = try values.decodeIfPresent(String.self, forKey: .plan)
    }
}

enum Side: String, Codable { case left, right }
enum Page { case today, tomorrow }

struct Notebook: Codable {
    var side: Side
    var open: Bool
    var openT: Bool?
    var tabOffset: Double?
    var items: [PaperTask]

    static func seed(now: Date) -> Notebook {
        Notebook(side: .left, open: true, openT: false, items: [
            PaperTask(text: "buy pears at the market", star: true),
            PaperTask(text: "water the plants"),
            PaperTask(text: "make a to do list"),
            PaperTask(text: "reply to emails", doneAt: now),
        ])
    }
}

final class TaskStore {
    static let defaultURL = URL.applicationSupportDirectory
        .appendingPathComponent("PaperTab/Notebook.json", isDirectory: false)

    private(set) var notebook: Notebook
    private let file: URL
    private let now: () -> Date
    private(set) var launchError: Error?
    var reportError: (Error) -> Void = { NSLog("PaperTab could not save: %@", $0.localizedDescription) }

    init(file: URL = TaskStore.defaultURL, now: @escaping () -> Date = Date.init) {
        self.file = file
        self.now = now
        if FileManager.default.fileExists(atPath: file.path) {
            do {
                notebook = try Self.read(file)
            } catch {
                notebook = Notebook.seed(now: now())
                launchError = error
            }
        } else {
            notebook = Notebook.seed(now: now())
        }
        synchronizeDay()
    }

    static func read(_ url: URL) throws -> Notebook {
        let decoded = try JSONDecoder().decode(Notebook.self, from: Data(contentsOf: url))
        guard Set(decoded.items.map(\.id)).count == decoded.items.count else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return decoded
    }

    func save() throws {
        // Keep an unreadable file intact until the user explicitly imports a replacement.
        if let launchError { throw launchError }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(notebook).write(to: file, options: .atomic)
    }

    private func persist() {
        do { try save() } catch { reportError(error) }
    }

    func replace(with imported: Notebook) throws {
        let previous = notebook
        let previousError = launchError
        notebook = imported
        launchError = nil
        do { try save() } catch {
            notebook = previous
            launchError = previousError
            throw error
        }
        synchronizeDay()
    }

    func setTabOffset(_ offset: Double) {
        guard notebook.tabOffset != offset else { return }
        notebook.tabOffset = offset
        persist()
    }

    func setDrawer(side: Side, open: Bool, tomorrow: Bool) {
        guard notebook.side != side || notebook.open != open || notebook.openT != tomorrow else { return }
        notebook.side = side
        notebook.open = open
        notebook.openT = tomorrow
        persist()
    }

    private func dayKey(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func plan(for page: Page) -> String? {
        guard page == .tomorrow else { return nil }
        let today = now()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        return dayKey(tomorrow)
    }

    @discardableResult
    func synchronizeDay() -> Bool {
        let key = dayKey(now())
        let due = notebook.items.filter { ($0.plan ?? "~") <= key }
        guard !due.isEmpty else { return false }
        let ids = Set(due.map(\.id))
        notebook.items.removeAll { ids.contains($0.id) }
        notebook.items.append(contentsOf: due.map { item in
            var task = item
            task.plan = nil
            return task
        })
        persist()
        return true
    }

    func rows(on page: Page, completed: Bool = false) -> [PaperTask] {
        let rows = notebook.items.filter { ($0.plan == nil) == (page == .today) && $0.done == completed }
        if completed { return rows.sorted { ($0.doneAt ?? 0) > ($1.doneAt ?? 0) } }
        return rows.filter(\.star) + rows.filter { !$0.star }
    }

    func progress() -> (remaining: Int, done: Int) {
        let calendar = Calendar.current
        let date = now()
        let finished = rows(on: .today, completed: true).filter { task in
            guard let timestamp = task.doneAt else { return false }
            return calendar.isDate(Date(timeIntervalSince1970: timestamp / 1_000), inSameDayAs: date)
        }
        return (rows(on: .today).count, finished.count)
    }

    private func clean(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
    }

    func add(_ text: String, to page: Page) -> Bool {
        let text = clean(text)
        guard !text.isEmpty else { return false }
        notebook.items.append(PaperTask(text: text, plan: plan(for: page)))
        persist()
        return true
    }

    func rename(_ id: String, to text: String) {
        let text = clean(text)
        guard !text.isEmpty, let index = index(of: id), notebook.items[index].text != text else { return }
        notebook.items[index].text = text
        persist()
    }

    func toggleDone(_ id: String) {
        guard let index = index(of: id) else { return }
        notebook.items[index].done.toggle()
        notebook.items[index].doneAt = notebook.items[index].done ? now().timeIntervalSince1970 * 1_000 : nil
        persist()
    }

    func toggleStar(_ id: String) {
        guard let index = index(of: id) else { return }
        notebook.items[index].star.toggle()
        persist()
    }

    func remove(_ id: String) {
        guard let index = index(of: id) else { return }
        notebook.items.remove(at: index)
        persist()
    }

    func clearTasks(on page: Page, completed: Bool) -> Bool {
        let previous = notebook.items
        notebook.items.removeAll { ($0.plan == nil) == (page == .today) && $0.done == completed }
        guard notebook.items.count != previous.count else { return true }
        do {
            try save()
            return true
        } catch {
            notebook.items = previous
            reportError(error)
            return false
        }
    }

    func move(_ id: String, to page: Page, before target: String?) {
        guard let index = index(of: id), !notebook.items[index].done, target != id else { return }
        var task = notebook.items.remove(at: index)
        task.plan = plan(for: page)
        // Keep important tasks in their own group when dropped over another group.
        let sameGroup = rows(on: page).filter { $0.star == task.star }
        let insertion: Int
        if let target, sameGroup.contains(where: { $0.id == target }), let targetIndex = self.index(of: target) {
            insertion = targetIndex
        } else if let last = sameGroup.last, let lastIndex = self.index(of: last.id) {
            insertion = lastIndex + 1
        } else {
            insertion = notebook.items.count
        }
        notebook.items.insert(task, at: insertion)
        persist()
    }

    private func index(of id: String) -> Int? { notebook.items.firstIndex { $0.id == id } }
}
