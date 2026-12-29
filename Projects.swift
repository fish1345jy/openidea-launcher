import Foundation
import CryptoKit

struct Visit: Codable, Equatable {
    var time: Double
    var alias: String?
}

struct Project {
    let path: String
    let name: String
    let visit: Visit
    let exists: Bool
    let shortPath: String

    init(_ path: String, visit: Visit, exists: Bool, home: String) {
        self.path = path
        name = (path as NSString).lastPathComponent
        self.visit = visit
        self.exists = exists
        shortPath = path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    static func search(_ text: String, in list: [Project]) -> [Project] {
        let query = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return list }
        let terms = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        func match(_ name: String) -> Int? {
            if name == query { return 0 }
            if name.hasPrefix(query) { return 1 }
            if name.contains(query) { return 2 }
            if terms.allSatisfy({ name.contains($0) }) { return 3 }
            if terms.count == 1 {
                var tail = name[...]
                for c in query {
                    guard let i = tail.firstIndex(of: c) else { return nil }
                    tail = tail[tail.index(after: i)...]
                }
                return 4
            }
            return nil
        }
        // 同一匹配等级保持最近打开顺序，目录只参与精确片段匹配。
        var buckets = Array(repeating: [Project](), count: 12)
        for project in list {
            let rank = match(project.name.lowercased())
            let aliasRank = project.visit.alias.flatMap { match($0.lowercased()) }
            var score = min(rank ?? 6, aliasRank ?? 6)
            if score == 6 {
                let path = project.shortPath.lowercased()
                guard terms.allSatisfy({ path.contains($0) }) || project.path.lowercased().contains(query) else { continue }
                score = 5
            }
            buckets[score + (project.exists ? 0 : 6)].append(project)
        }
        return buckets.flatMap { $0 }
    }
}

final class Catalog {
    let home: String
    let support: String
    let fm = FileManager.default
    let historyURL: URL
    private(set) var visits: [String: Visit] = [:]
    private let defaults: UserDefaults
    private var removed: Set<String>
    private var saved: [String: Visit] = [:]
    private let keys = ["pom.xml", "settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts"]
    private let skipped: Set<String> = ["build", "target", "node_modules", "dist", "vendor", "out", "bin", "venv", "Pods"]

    init(home: String = NSHomeDirectory(), defaults: UserDefaults = .standard) {
        self.defaults = defaults
        removed = Set(defaults.stringArray(forKey: "removedMissing") ?? [])
        self.home = home
        support = home + "/Library/Application Support"
        historyURL = URL(fileURLWithPath: support + "/OpenIDEA Launcher/history.json")
        if fm.fileExists(atPath: historyURL.path) {
            do {
                saved = try JSONDecoder().decode([String: Visit].self, from: Data(contentsOf: historyURL))
                visits = removed.isEmpty ? saved : saved.filter { !removed.contains(fingerprint($0.key)) }
            } catch { NSLog("历史记录读取失败：%@", error.localizedDescription) }
        }
    }

    private func fingerprint(_ path: String) -> String {
        Data(SHA256.hash(data: Data(path.utf8))).base64EncodedString()
    }

    private func isDirectory(_ path: String) -> Bool {
        var directory: ObjCBool = false
        return fm.fileExists(atPath: path, isDirectory: &directory) && directory.boolValue
    }

    // IDE 仍会提供旧记录，只保留路径摘要以防下次刷新再次导入。
    func removeMissing(_ path: String) {
        guard !isDirectory(path), visits.removeValue(forKey: path) != nil else { return }
        removed.insert(fingerprint(path))
        defaults.set(Array(removed), forKey: "removedMissing")
    }

    func note(_ raw: String, time: Double, alias: String? = nil) {
        let expanded = raw.replacingOccurrences(of: "$USER_HOME$", with: home)
        guard expanded.hasPrefix("/"), expanded != "/" else { return }
        let path = URL(fileURLWithPath: expanded, isDirectory: true).standardizedFileURL.path
        if !removed.isEmpty {
            let id = fingerprint(path)
            if removed.contains(id) {
                guard isDirectory(path) else { return }
                removed.remove(id)
                defaults.set(Array(removed), forKey: "removedMissing")
            }
        }
        var visit = visits[path] ?? Visit(time: 0)
        if let alias, !alias.isEmpty, alias != (path as NSString).lastPathComponent, time >= visit.time || visit.alias == nil {
            visit.alias = alias
        }
        visit.time = max(time, visit.time)
        visits[path] = visit
    }

    func persist() throws {
        guard visits != saved else { return }
        try fm.createDirectory(at: historyURL.deletingLastPathComponent(), withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(visits).write(to: historyURL, options: .atomic)
        saved = visits
    }

    private func readIDEA(_ path: String) {
        guard let data = fm.contents(atPath: path),
              let xml = try? XMLDocument(data: data, options: [.nodeLoadExternalEntitiesNever]) else { return }
        let root = "/application/component[@name='RecentProjectsManager']"
        for entry in (try? xml.nodes(forXPath: root + "/option[@name='additionalInfo']/map/entry")) ?? [] {
            guard let path = (entry as? XMLElement)?.attribute(forName: "key")?.stringValue else { continue }
            let timestamps = (try? entry.nodes(forXPath: ".//option[@name='activationTimestamp' or @name='projectOpenTimestamp']/@value")) ?? []
            let name = try? entry.nodes(forXPath: ".//option[@name='displayName']/@value").first?.stringValue
            note(path, time: timestamps.compactMap { Double($0.stringValue ?? "") }.max() ?? 0, alias: name)
        }
        let paths = root + "//option[@name='projects' or @name='recentPaths']//option/@value | " + root + "/option[@name='lastOpenedProject']/@value"
        for node in (try? xml.nodes(forXPath: paths)) ?? [] { note(node.stringValue ?? "", time: 0) }
    }

    private func names(_ path: String) -> [String] {
        (try? fm.contentsOfDirectory(atPath: path)) ?? []
    }

    private func readToolbox(_ dir: String) {
        var ideaChannels = Set<String>()
        if let data = fm.contents(atPath: dir + "/state.json"),
           let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let tools = state["tools"] as? [[String: Any]] {
            for tool in tools {
                guard let id = tool["toolId"] as? String, id.hasPrefix("IDEA"),
                      let channel = tool["channelId"] as? String else { continue }
                ideaChannels.insert(channel)
            }
        }
        guard let data = fm.contents(atPath: dir + "/.settings.json"),
              let settings = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let projects = settings["projects"] as? [String: Any] else { return }
        for (path, raw) in projects {
            guard let meta = raw as? [String: Any], meta["hidden"] == nil else { continue }
            let launch = (meta["launchMethod"] as? String).map { $0.hasPrefix("open-") ? String($0.dropFirst(5)) : $0 }
            let channels = [meta["newOpen"] as? String, launch].compactMap { $0 }
            // 仅导入与 IntelliJ IDEA 关联的项目，避免混入其他 JetBrains IDE 的非 Java 项目。
            if channels.contains(where: { ideaChannels.contains($0) || $0.hasPrefix("IDEA-") }) {
                note(path, time: 0)
            }
        }
    }

    func readHistory() {
        let open = support + "/ai.l0ng.openidea"
        func items(_ file: String) -> [[String: Any]] {
            guard let data = fm.contents(atPath: open + "/" + file) else { return [] }
            return (try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]) ?? []
        }
        for item in items("recent.json") {
            if let path = item["path"] as? String {
                note(path, time: item["openedAtMs"] as? Double ?? 0, alias: item["name"] as? String)
            }
        }
        for group in items("recent-groups.json") {
            for path in group["paths"] as? [String] ?? [] { note(path, time: 0) }
        }
        for id in names(open + "/history") {
            if let path = try? String(contentsOfFile: open + "/history/" + id + "/project-root", encoding: .utf8) {
                note(path.trimmingCharacters(in: .newlines), time: 0)
            }
        }
        let jb = support + "/JetBrains"
        for version in names(jb) where version.hasPrefix("IntelliJIdea") || version.hasPrefix("IdeaIC") {
            readIDEA(jb + "/" + version + "/options/recentProjects.xml")
        }
        readToolbox(jb + "/Toolbox")
    }

    func scan(roots: [String] = []) -> [Project] {
        readHistory()
        var paths = Set(visits.keys)
        func walk(_ path: String, depth: Int) {
            // 遇到构建根目录就停止，曾单独打开的子模块由历史记录保留。
            if keys.contains(where: { fm.fileExists(atPath: path + "/" + $0) }) {
                paths.insert(path)
                return
            }
            if let xml = try? String(contentsOfFile: path + "/.idea/misc.xml", encoding: .utf8),
               xml.contains("JavaSDK") || xml.contains("MavenProjectsManager") { paths.insert(path) }
            guard depth < 3 else { return }
            for name in names(path) where !name.hasPrefix(".") && !skipped.contains(name) {
                let url = URL(fileURLWithPath: path, isDirectory: true).appendingPathComponent(name, isDirectory: true)
                guard let info = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                      info.isDirectory == true, info.isSymbolicLink != true else { continue }
                walk(url.path, depth: depth + 1)
            }
        }
        for root in roots where isDirectory(root) { walk(root, depth: 0) }
        return paths.map { path in
            Project(path, visit: visits[path] ?? Visit(time: 0), exists: isDirectory(path), home: home)
        }.sorted {
            if $0.exists != $1.exists { return $0.exists }
            if $0.visit.time != $1.visit.time { return $0.visit.time > $1.visit.time }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}
