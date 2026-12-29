import Foundation

let fm = FileManager.default
let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let home = base.path
let suite = "launcher-tests-" + UUID().uuidString
let preferences = UserDefaults(suiteName: suite)!
defer {
    preferences.removePersistentDomain(forName: suite)
    try? fm.removeItem(at: base)
}
func write(_ relative: String, _ content: String = "") throws {
    let url = base.appendingPathComponent(relative)
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try content.write(to: url, atomically: true, encoding: .utf8)
}
let jb = "Library/Application Support/JetBrains/IntelliJIdea2026.1/options/recentProjects.xml"
let open = "Library/Application Support/ai.l0ng.openidea"
let live = home + "/work/alpha-orders"
let stale = home + "/old/alpha-orders"
let xml = """
<application><component name="RecentProjectsManager">
  <option name="additionalInfo"><map>
    <entry key="$USER_HOME$/old/alpha-orders"><value><RecentProjectMetaInfo>
      <option name="projectOpenTimestamp" value="900"/>
    </RecentProjectMetaInfo></value></entry>
    <entry key="$USER_HOME$/work/alpha-orders"><value><RecentProjectMetaInfo>
      <option name="activationTimestamp" value="120"/>
    </RecentProjectMetaInfo></value></entry>
  </map></option>
  <option name="groups"><list><ProjectGroup><option name="projects"><list>
    <option value="$USER_HOME$/archive/from-group"/>
  </list></option></ProjectGroup></list></option>
</component></application>
"""
try write(jb, xml)
try write(open + "/recent.json", """
[{"path":"\(live)","openedAtMs":200,"name":"Web API"}]
""")
try write(open + "/history/123/project-root", home + "/archive/from-history")
try write(open + "/recent-groups.json", """
[{"paths":["\(home)/archive/open-group"]}]
""")
let tb = "Library/Application Support/JetBrains/Toolbox"
let tbIdea = home + "/toolbox/from-toolbox-idea"
let tbLegacy = home + "/toolbox/from-toolbox-legacy"
let tbHidden = home + "/toolbox/from-toolbox-hidden"
let tbPyCharm = home + "/toolbox/from-toolbox-pycharm"
try write(tb + "/state.json", """
{"tools":[
  {"toolId":"IDEA-U","channelId":"chan-idea"},
  {"toolId":"PyCharm-P","channelId":"chan-py"}
]}
""")
try write(tb + "/.settings.json", """
{"projects":{
  "\(tbIdea)":{"newOpen":"chan-idea"},
  "\(tbLegacy)":{"launchMethod":"open-IDEA-C-12345"},
  "\(tbHidden)":{"newOpen":"chan-idea","hidden":"2026-01-01T00:00:00"},
  "\(tbPyCharm)":{"newOpen":"chan-py","launchMethod":"open-chan-py"}
}}
""")
try write("toolbox/from-toolbox-idea/pom.xml")
try write("work/alpha-orders/pom.xml")
try write("work/alpha-orders/module/pom.xml")
try write("work/level two/beta/settings.gradle.kts")
try write("work/tools/core/gamma/.idea/misc.xml", "<project>JavaSDK</project>")
try write("work/target/unwanted/pom.xml")
try write("second/other/build.gradle")
try fm.createSymbolicLink(atPath: home + "/work/link", withDestinationPath: home + "/second")
let roots = [home + "/work", home + "/second/other"]
let catalog = Catalog(home: home, defaults: preferences)
let history = catalog.scan()
precondition(history.count == 7 && history.first?.path == live)
precondition(history.contains { $0.path == tbIdea && $0.exists })
precondition(history.contains { $0.path == tbLegacy && !$0.exists })
precondition(!history.contains { $0.path == tbHidden || $0.path == tbPyCharm })
precondition(history.first?.visit.time == 200)
let scanned = catalog.scan(roots: roots)
precondition(scanned.count == 10)
precondition(Set(scanned.filter(\.exists).map(\.name)) == ["alpha-orders", "beta", "from-toolbox-idea", "gamma", "other"])
precondition(Project.search("ORD alpha", in: scanned).first?.path == live)
precondition(Project.search("ao", in: scanned).first?.path == live)
precondition(Project.search("WEB API", in: scanned).first?.path == live)
precondition(Project.search("alpha-orders", in: scanned).count == 2)
precondition(catalog.scan().count == 7)
catalog.removeMissing(live)
catalog.removeMissing(stale)
precondition(catalog.scan().contains { $0.path == live })
precondition(!catalog.visits.keys.contains(stale))
try catalog.persist()
let reloaded = Catalog(home: home, defaults: preferences)
precondition(!reloaded.scan().contains { $0.path == stale })
let unchanged = try String(contentsOfFile: home + "/" + jb, encoding: .utf8)
precondition(unchanged == xml && fm.fileExists(atPath: live + "/pom.xml"))
try write("old/alpha-orders/pom.xml")
precondition(reloaded.scan().contains { $0.path == stale && $0.exists })
try write(open + "/recent.json", "[]")
try write(jb, "<application/>")
precondition(reloaded.scan().contains { $0.path == live })
print("通过：历史合并、Toolbox 过滤、别名和模糊搜索、目录选择、扫描边界、同名保护、失效移除、重启及恢复。")
