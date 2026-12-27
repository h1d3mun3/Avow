import Testing
import Foundation
import SwiftData
@testable import Avow

@Suite("ImportService")
struct ImportServiceTests {

    // MARK: - JSON round trip

    @Test func importJSON_roundTripsFullGraph() throws {
        // Whole-second dates: .iso8601 drops sub-second precision.
        let createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        let start = Date(timeIntervalSince1970: 1_700_000_100)
        let end = Date(timeIntervalSince1970: 1_700_003_700)

        let source = try makeInMemoryContext()
        let project = Project(name: "Work", sortOrder: 3)
        project.isArchived = true
        project.createdAt = createdAt
        project.updatedAt = createdAt
        source.insert(project)
        let task = Task(name: "Build", project: project)
        task.status = .completed
        task.createdAt = createdAt
        task.updatedAt = createdAt
        source.insert(task)
        let facet = Facet(name: "Coding")
        facet.createdAt = createdAt
        source.insert(facet)
        task.facets.append(facet)
        let group = ProjectGroup(name: "Client A")
        group.createdAt = createdAt
        source.insert(group)
        project.projectGroups.append(group)
        let entry = TimeEntry(startDate: start, task: task)
        entry.endDate = end
        entry.createdAt = createdAt
        source.insert(entry)
        try source.save()

        let data = try ExportService().buildJSONData(from: [project], facets: [facet], projectGroups: [group])

        // Import into a fresh, empty store.
        let dest = try makeInMemoryContext()
        try ImportService(context: dest).importJSON(data, mode: .replace)

        let projects = try dest.fetch(FetchDescriptor<Project>())
        #expect(projects.count == 1)
        let p = try #require(projects.first)
        #expect(p.id == project.id)
        #expect(p.name == "Work")
        #expect(p.sortOrder == 3)
        #expect(p.isArchived == true)
        #expect(p.createdAt == createdAt)

        #expect(p.tasks.count == 1)
        let t = try #require(p.tasks.first)
        #expect(t.id == task.id)
        #expect(t.status == .completed)
        #expect(t.facets.map(\.name) == ["Coding"])

        #expect(t.timeEntries.count == 1)
        let e = try #require(t.timeEntries.first)
        #expect(e.id == entry.id)
        #expect(e.startDate == start)
        #expect(e.endDate == end)
        #expect(e.createdAt == createdAt)

        #expect(p.projectGroups.map(\.name) == ["Client A"])

        let facets = try dest.fetch(FetchDescriptor<Facet>())
        #expect(facets.count == 1)
        #expect(facets.first?.id == facet.id)

        let groups = try dest.fetch(FetchDescriptor<ProjectGroup>())
        #expect(groups.count == 1)
        #expect(groups.first?.id == group.id)
    }

    @Test func importJSON_mergeIsIdempotent() throws {
        let source = try makeInMemoryContext()
        let project = Project(name: "P")
        source.insert(project)
        let task = Task(name: "T", project: project)
        source.insert(task)
        let entry = TimeEntry(startDate: .now, task: task)
        entry.endDate = Date(timeIntervalSinceNow: 60)
        source.insert(entry)
        try source.save()
        let data = try ExportService().buildJSONData(from: [project])

        let dest = try makeInMemoryContext()
        try ImportService(context: dest).importJSON(data, mode: .merge)
        try ImportService(context: dest).importJSON(data, mode: .merge)

        // Importing the same file twice must not duplicate anything.
        #expect(try dest.fetch(FetchDescriptor<Project>()).count == 1)
        #expect(try dest.fetch(FetchDescriptor<Task>()).count == 1)
        #expect(try dest.fetch(FetchDescriptor<TimeEntry>()).count == 1)
    }

    @Test func importJSON_mergeKeepsExistingAndUpdatesMatching() throws {
        let dest = try makeInMemoryContext()
        let existing = Project(name: "Existing")
        dest.insert(existing)
        let toUpdate = Project(name: "Old Name")
        dest.insert(toUpdate)
        try dest.save()

        // A file that renames `toUpdate` and adds a brand-new project.
        let source = try makeInMemoryContext()
        let renamed = Project(name: "New Name")
        renamed.id = toUpdate.id
        source.insert(renamed)
        let added = Project(name: "Added")
        source.insert(added)
        try source.save()
        let data = try ExportService().buildJSONData(from: [renamed, added])

        try ImportService(context: dest).importJSON(data, mode: .merge)

        let names = Set(try dest.fetch(FetchDescriptor<Project>()).map(\.name))
        #expect(names == ["Existing", "New Name", "Added"])
    }

    @Test func importJSON_replaceWipesExisting() throws {
        let dest = try makeInMemoryContext()
        let stale = Project(name: "Stale")
        dest.insert(stale)
        try dest.save()

        let source = try makeInMemoryContext()
        let fresh = Project(name: "Fresh")
        source.insert(fresh)
        try source.save()
        let data = try ExportService().buildJSONData(from: [fresh])

        try ImportService(context: dest).importJSON(data, mode: .replace)

        let projects = try dest.fetch(FetchDescriptor<Project>())
        #expect(projects.map(\.name) == ["Fresh"])
    }

    @Test func importJSON_reconcilesFacetByNameToAvoidDuplicate() throws {
        // A facet with the same name already exists under a different id.
        let dest = try makeInMemoryContext()
        let preExisting = Facet(name: "Coding")
        dest.insert(preExisting)
        try dest.save()

        let source = try makeInMemoryContext()
        let project = Project(name: "P")
        source.insert(project)
        let task = Task(name: "T", project: project)
        source.insert(task)
        let facet = Facet(name: "Coding") // different id, same unique name
        source.insert(facet)
        task.facets.append(facet)
        try source.save()
        let data = try ExportService().buildJSONData(from: [project], facets: [facet])

        try ImportService(context: dest).importJSON(data, mode: .merge)

        let facets = try dest.fetch(FetchDescriptor<Facet>())
        #expect(facets.count == 1)
        #expect(facets.first?.id == preExisting.id)
        // The imported task should attach to the reconciled (pre-existing) facet.
        let task2 = try #require(try dest.fetch(FetchDescriptor<Task>()).first)
        #expect(task2.facets.first?.id == preExisting.id)
    }

    @Test func importJSON_reconcilesProjectGroupByNameToAvoidDuplicate() throws {
        // A group with the same name already exists under a different id.
        let dest = try makeInMemoryContext()
        let preExisting = ProjectGroup(name: "Client A")
        dest.insert(preExisting)
        try dest.save()

        let source = try makeInMemoryContext()
        let project = Project(name: "P")
        source.insert(project)
        let group = ProjectGroup(name: "Client A") // different id, same unique name
        source.insert(group)
        project.projectGroups.append(group)
        try source.save()
        let data = try ExportService().buildJSONData(from: [project], projectGroups: [group])

        try ImportService(context: dest).importJSON(data, mode: .merge)

        let groups = try dest.fetch(FetchDescriptor<ProjectGroup>())
        #expect(groups.count == 1)
        #expect(groups.first?.id == preExisting.id)
        // The imported project should attach to the reconciled (pre-existing) group.
        let project2 = try #require(try dest.fetch(FetchDescriptor<Project>()).first)
        #expect(project2.projectGroups.first?.id == preExisting.id)
    }

    // MARK: - Review-driven fixes

    @Test func importJSON_mergeUpdatesFacetMatchedById() throws {
        let dest = try makeInMemoryContext()
        let original = Facet(name: "Coding")
        dest.insert(original)
        try dest.save()

        // Same facet id, renamed in the source file.
        let source = try makeInMemoryContext()
        let renamed = Facet(name: "Programming")
        renamed.id = original.id
        source.insert(renamed)
        try source.save()
        let data = try ExportService().buildJSONData(from: [], facets: [renamed])

        try ImportService(context: dest).importJSON(data, mode: .merge)

        let facets = try dest.fetch(FetchDescriptor<Facet>())
        #expect(facets.count == 1)
        #expect(facets.first?.name == "Programming")
    }

    @Test func importJSON_replace_reimportingSameFileWithCollidingIdsAndNames() throws {
        // The store already holds the exact data being replace-imported (same ids, same unique
        // facet name). The delete+insert must succeed atomically without duplicating or crashing.
        let dest = try makeInMemoryContext()
        let project = Project(name: "Work")
        dest.insert(project)
        let task = Task(name: "Build", project: project)
        dest.insert(task)
        let facet = Facet(name: "Coding")
        dest.insert(facet)
        task.facets.append(facet)
        let group = ProjectGroup(name: "Client A")
        dest.insert(group)
        project.projectGroups.append(group)
        let entry = TimeEntry(startDate: Date(timeIntervalSince1970: 1_700_000_000), task: task)
        entry.endDate = Date(timeIntervalSince1970: 1_700_003_600)
        dest.insert(entry)
        try dest.save()

        let data = try ExportService().buildJSONData(from: [project], facets: [facet], projectGroups: [group])
        try ImportService(context: dest).importJSON(data, mode: .replace)

        #expect(try dest.fetch(FetchDescriptor<Project>()).count == 1)
        #expect(try dest.fetch(FetchDescriptor<Task>()).count == 1)
        #expect(try dest.fetch(FetchDescriptor<TimeEntry>()).count == 1)
        #expect(try dest.fetch(FetchDescriptor<Facet>()).count == 1)
        #expect(try dest.fetch(FetchDescriptor<ProjectGroup>()).count == 1)
    }

    // MARK: - Files that can't be imported

    private func importErrorMessage(_ json: String) throws -> String {
        let dest = try makeInMemoryContext()
        let error = #expect(throws: ImportService.ImportError.self) {
            try ImportService(context: dest).importJSON(Data(json.utf8), mode: .merge)
        }
        return try #require(error).localizedDescription
    }

    @Test func importJSON_unsupportedFutureVersion_throwsFriendlyError() throws {
        let json = "{\"version\": 99, \"exportedAt\": \"2023-11-14T22:13:20Z\", \"facets\": [], \"projects\": []}"
        let message = try importErrorMessage(json)
        #expect(message.contains("newer version"))
    }

    @Test func importJSON_garbageFile_throwsInvalidFile() throws {
        let message = try importErrorMessage("not json")
        #expect(message.contains("couldn't be read"))
    }

    @Test(arguments: [
        // A project without its fields.
        #"{"version": 4, "exportedAt": "2023-11-14T22:13:20Z", "facets": [], "projectGroups": [], "projects": [{"id": "broken"}]}"#,
        // No groups, which every file since version 3 has.
        #"{"version": 4, "exportedAt": "2023-11-14T22:13:20Z", "facets": [], "projects": []}"#,
        // isArchived missing from a facet, then from a group.
        #"{"version": 4, "exportedAt": "2023-11-14T22:13:20Z", "facets": [{"id": "11111111-1111-1111-1111-111111111111", "name": "Coding", "createdAt": "2023-11-14T22:13:20Z"}], "projectGroups": [], "projects": []}"#,
        #"{"version": 4, "exportedAt": "2023-11-14T22:13:20Z", "facets": [], "projectGroups": [{"id": "22222222-2222-2222-2222-222222222222", "name": "Client A", "createdAt": "2023-11-14T22:13:20Z"}], "projects": []}"#,
        #"{"version": 0}"#,
    ])
    func importJSON_damagedFile_throwsInvalidFile(json: String) throws {
        let message = try importErrorMessage(json)
        #expect(message.contains("couldn't be read"))
    }

    @Test func importJSON_newerVersionWithUnknownShape_throwsUnsupportedVersion() throws {
        let message = try importErrorMessage(#"{"version": 99, "projects": "different shape"}"#)
        #expect(message.contains("newer version"))
    }

    @Test func importJSON_version1File_throwsObsoleteVersion() throws {
        // As written by Avow 0.1.1.
        let json = """
        {"version": 1, "exportedAt": "2023-11-14T22:13:20Z",
         "projects": [{"id": "33333333-3333-3333-3333-333333333333", "name": "Work", "createdAt": "2023-11-14T22:13:20Z",
           "tasks": [{"id": "44444444-4444-4444-4444-444444444444", "name": "Build", "status": "active", "createdAt": "2023-11-14T22:13:20Z",
             "timeEntries": [{"id": "55555555-5555-5555-5555-555555555555", "startDate": "2023-11-14T22:13:20Z", "endDate": "2023-11-14T23:13:20Z"}]}]}]}
        """
        let message = try importErrorMessage(json)
        #expect(message.contains("Avow 0.1"))
        #expect(!message.contains("newer"))
    }

    // MARK: - Older versions

    /// As written by Avow 0.5.0.
    private static let version2JSON = """
    {"version": 2, "exportedAt": "2023-11-14T22:13:20Z",
     "facets": [{"id": "11111111-1111-1111-1111-111111111111", "name": "Coding", "createdAt": "2023-11-14T22:13:20Z"}],
     "projects": [{"id": "33333333-3333-3333-3333-333333333333", "name": "Work", "sortOrder": 2, "isArchived": false,
       "createdAt": "2023-11-14T22:13:20Z", "updatedAt": "2023-11-14T22:13:20Z",
       "tasks": [{"id": "44444444-4444-4444-4444-444444444444", "name": "Build", "status": "active",
         "createdAt": "2023-11-14T22:13:20Z", "updatedAt": "2023-11-14T22:13:20Z",
         "facetIDs": ["11111111-1111-1111-1111-111111111111"],
         "timeEntries": [{"id": "55555555-5555-5555-5555-555555555555", "createdAt": "2023-11-14T22:13:20Z",
           "startDate": "2023-11-14T22:13:20Z", "endDate": "2023-11-14T23:13:20Z"}]}]}]}
    """

    @Test func importJSON_version2File_imports() throws {
        let dest = try makeInMemoryContext()

        try ImportService(context: dest).importJSON(Data(Self.version2JSON.utf8), mode: .replace)

        let project = try #require(try dest.fetch(FetchDescriptor<Project>()).first)
        #expect(project.name == "Work")
        #expect(project.sortOrder == 2)
        #expect(project.projectGroups.isEmpty)
        let task = try #require(project.tasks.first)
        #expect(task.facets.map(\.name) == ["Coding"])
        #expect(task.timeEntries.first?.duration == 3600)
    }

    @Test func importJSON_mergingVersion2File_keepsProjectGroups() throws {
        let dest = try makeInMemoryContext()
        let project = Project(name: "Work")
        project.id = try #require(UUID(uuidString: "33333333-3333-3333-3333-333333333333"))
        dest.insert(project)
        let group = ProjectGroup(name: "Client A")
        dest.insert(group)
        project.projectGroups.append(group)
        try dest.save()

        try ImportService(context: dest).importJSON(Data(Self.version2JSON.utf8), mode: .merge)

        #expect(project.projectGroups.map(\.name) == ["Client A"])
    }

    @Test func importJSON_mergingVersion3File_keepsArchivedFacetAndGroup() throws {
        let dest = try makeInMemoryContext()
        let facet = Facet(name: "Old")
        facet.isArchived = true
        dest.insert(facet)
        let group = ProjectGroup(name: "OldGroup")
        group.isArchived = true
        dest.insert(group)
        try dest.save()
        let json = """
        {"version": 3, "exportedAt": "2023-11-14T22:13:20Z",
         "facets": [{"id": "\(facet.id)", "name": "Old", "createdAt": "2023-11-14T22:13:20Z"}],
         "projectGroups": [{"id": "\(group.id)", "name": "OldGroup", "createdAt": "2023-11-14T22:13:20Z"}],
         "projects": []}
        """

        try ImportService(context: dest).importJSON(Data(json.utf8), mode: .merge)

        #expect(facet.isArchived)
        #expect(group.isArchived)
    }

    @Test func importJSON_roundTripsArchivedFacetAndGroup() throws {
        let source = try makeInMemoryContext()
        let facet = Facet(name: "Coding")
        facet.isArchived = true
        let group = ProjectGroup(name: "Client A")
        group.isArchived = true
        source.insert(facet)
        source.insert(group)
        try source.save()

        let data = try ExportService().buildJSONData(from: [], facets: [facet], projectGroups: [group])
        let dest = try makeInMemoryContext()
        try ImportService(context: dest).importJSON(data, mode: .merge)

        #expect(try dest.fetch(FetchDescriptor<Facet>()).first?.isArchived == true)
        #expect(try dest.fetch(FetchDescriptor<ProjectGroup>()).first?.isArchived == true)
    }

    @Test func importJSON_version3FileWithoutIsArchived_importsAsNotArchived() throws {
        let json = """
        {"version": 3, "exportedAt": "2023-11-14T22:13:20Z",
         "facets": [{"id": "11111111-1111-1111-1111-111111111111", "name": "Old", "createdAt": "2023-11-14T22:13:20Z"}],
         "projectGroups": [{"id": "22222222-2222-2222-2222-222222222222", "name": "OldGroup", "createdAt": "2023-11-14T22:13:20Z"}],
         "projects": []}
        """
        let dest = try makeInMemoryContext()

        try ImportService(context: dest).importJSON(Data(json.utf8), mode: .merge)

        #expect(try dest.fetch(FetchDescriptor<Facet>()).first?.isArchived == false)
        #expect(try dest.fetch(FetchDescriptor<ProjectGroup>()).first?.isArchived == false)
    }

    // MARK: - Entries running at the export

    // Whole-second dates: .iso8601 drops sub-second precision.
    private static let start = Date(timeIntervalSince1970: 1_700_000_000)
    private static let exportedAt = start.addingTimeInterval(600)

    /// Inserts a Project -> Task -> TimeEntry chain, running if `end` is nil.
    private func insertEntry(in context: ModelContext, start: Date, end: Date? = nil) throws -> TimeEntry {
        let project = Project(name: "P")
        context.insert(project)
        let task = Task(name: "T", project: project)
        context.insert(task)
        let entry = TimeEntry(startDate: start, task: task)
        entry.endDate = end
        context.insert(entry)
        try context.save()
        return entry
    }

    private func backup(of context: ModelContext, exportedAt: Date = exportedAt) throws -> Data {
        try ExportService().buildJSONData(from: context.fetch(FetchDescriptor<Project>()), exportedAt: exportedAt)
    }

    @Test(arguments: [ImportService.Mode.merge, .replace])
    func importJSON_runningEntry_endsAtExport(mode: ImportService.Mode) throws {
        let source = try makeInMemoryContext()
        _ = try insertEntry(in: source, start: Self.start)
        let data = try backup(of: source)

        let dest = try makeInMemoryContext()
        try ImportService(context: dest).importJSON(data, mode: mode)

        let imported = try #require(try dest.fetch(FetchDescriptor<TimeEntry>()).first)
        #expect(imported.startDate == Self.start)
        #expect(imported.endDate == Self.exportedAt)
    }

    @Test func importJSON_runningEntryStartingAfterExport_endsAtItsStart() throws {
        let source = try makeInMemoryContext()
        _ = try insertEntry(in: source, start: Self.start)
        let data = try backup(of: source, exportedAt: Self.start.addingTimeInterval(-60))

        let dest = try makeInMemoryContext()
        try ImportService(context: dest).importJSON(data, mode: .merge)

        #expect(try dest.fetch(FetchDescriptor<TimeEntry>()).first?.endDate == Self.start)
    }

    @Test func importJSON_replacingWithOwnBackup_endsRunningEntry() throws {
        let context = try makeInMemoryContext()
        _ = try insertEntry(in: context, start: Self.start)
        let data = try backup(of: context)

        try ImportService(context: context).importJSON(data, mode: .replace)

        #expect(try context.fetch(FetchDescriptor<TimeEntry>()).map(\.endDate) == [Self.exportedAt])
    }

    @Test func importJSON_mergeKeepsTimesOfEntryStoppedSinceExport() throws {
        let context = try makeInMemoryContext()
        let entry = try insertEntry(in: context, start: Self.start)
        let data = try backup(of: context)
        // Stopped, then moved to end before the start that is in the file.
        let newStart = Self.start.addingTimeInterval(-7200)
        let newEnd = Self.start.addingTimeInterval(-3600)
        entry.startDate = newStart
        entry.endDate = newEnd
        try context.save()

        try ImportService(context: context).importJSON(data, mode: .merge)

        #expect(entry.startDate == newStart)
        #expect(entry.endDate == newEnd)
    }

    @Test func importJSON_mergeKeepsEntryRunningIfItStillIs() throws {
        let context = try makeInMemoryContext()
        let entry = try insertEntry(in: context, start: Self.start)
        let data = try backup(of: context)

        try ImportService(context: context).importJSON(data, mode: .merge)

        #expect(entry.startDate == Self.start)
        #expect(entry.endDate == nil)
    }

    @Test func importJSON_mergeLeavesOnlyTheLocalEntryRunning() throws {
        let source = try makeInMemoryContext()
        _ = try insertEntry(in: source, start: Self.start)
        let data = try backup(of: source)

        let dest = try makeInMemoryContext()
        let local = try insertEntry(in: dest, start: Self.start.addingTimeInterval(5000))
        try ImportService(context: dest).importJSON(data, mode: .merge)

        let entries = try dest.fetch(FetchDescriptor<TimeEntry>())
        #expect(entries.count == 2)
        #expect(entries.filter { $0.endDate == nil }.map(\.id) == [local.id])
    }
}
