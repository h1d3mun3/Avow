import Foundation
import SwiftData

/// Restores a JSON backup produced by `ExportService` — a faithful round trip of every
/// Project/Task/TimeEntry/Facet. (CSV is export-only, for spreadsheet analysis, so there is
/// no CSV importer.) The one exception is an entry that was running at the export: an import never
/// starts a timer, so it comes back ended.
///
/// Each import runs inside a single `ModelContext` transaction, so a failure — including a
/// Replace that wipes existing data first — rolls back entirely rather than leaving a
/// half-written store.
struct ImportService {

    enum Mode {
        /// Keep existing data; update rows whose id matches, insert the rest. What the file doesn't
        /// say (see the optional fields of `ExportSchema`) stays as it is.
        case merge
        /// Delete everything first, then insert the file's contents (atomic with the insert).
        case replace
    }

    enum ImportError: LocalizedError {
        /// Written by a newer Avow.
        case unsupportedVersion(Int)
        /// Written by an Avow older than `ExportSchema.oldestReadableVersion`.
        case obsoleteVersion(Int)
        case invalidFile

        var errorDescription: String? {
            switch self {
            case .unsupportedVersion(let version):
                return "This file was made by a newer version of Avow (export version \(version)) and can't be imported."
            case .obsoleteVersion(let version):
                return "This file was made by Avow 0.1 (export version \(version)), whose format can't be imported."
            case .invalidFile:
                return "The file couldn't be read. Make sure it's a valid Avow JSON export."
            }
        }
    }

    private struct VersionProbe: Codable { let version: Int }

    let context: ModelContext

    func importJSON(from url: URL, mode: Mode) throws {
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw ImportError.invalidFile }
        try importJSON(data, mode: mode)
    }

    func importJSON(_ data: Data, mode: Mode) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // Judge the version before the contents, so that only a file from a newer Avow is reported
        // as one, and a damaged file is reported as damaged.
        guard let version = (try? decoder.decode(VersionProbe.self, from: data))?.version else {
            throw ImportError.invalidFile
        }
        guard version <= ExportSchema.version else { throw ImportError.unsupportedVersion(version) }
        guard version >= 1 else { throw ImportError.invalidFile }
        guard version >= ExportSchema.oldestReadableVersion else { throw ImportError.obsoleteVersion(version) }
        guard let schema = try? decoder.decode(ExportSchema.self, from: data), schema.hasFieldsOfItsVersion else {
            throw ImportError.invalidFile
        }

        try context.transaction {
            try applyJSON(schema, mode: mode)
        }
    }

    private func applyJSON(_ schema: ExportSchema, mode: Mode) throws {
        if mode == .replace {
            try DataAdminService(context: context).deleteAllData(saving: false)
        }

        // In replace mode the store is (pending) empty, so start from empty lookups and insert
        // everything fresh; in merge mode reconcile against what already exists.
        var facetsByID = mode == .replace ? [:] : try fetchByID(Facet.self, id: \.id)
        var facetsByName = Dictionary(facetsByID.values.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })

        // Resolve each exported facet to a model (existing by id, then by unique name, else new),
        // keyed by the id used in the file so tasks can wire up their facetIDs.
        var resolvedFacets: [UUID: Facet] = [:]
        for exported in schema.facets {
            let facet: Facet
            if let existing = facetsByID[exported.id] {
                facet = existing
            } else if let existing = facetsByName[exported.name] {
                facet = existing
            } else {
                facet = Facet(name: exported.name)
                facet.id = exported.id
                context.insert(facet)
            }
            // Reconcile mutable fields on every branch so a renamed facet round-trips. Keep the
            // name index in sync (drop the stale name) so a later same-name lookup still resolves.
            if facet.name != exported.name {
                facetsByName[facet.name] = nil
            }
            facet.name = exported.name
            facet.createdAt = exported.createdAt
            if let isArchived = exported.isArchived { facet.isArchived = isArchived }
            facetsByID[facet.id] = facet
            facetsByName[facet.name] = facet
            resolvedFacets[exported.id] = facet
        }

        // Same resolve-by-id-then-name approach for project groups.
        var groupsByID = mode == .replace ? [:] : try fetchByID(ProjectGroup.self, id: \.id)
        var groupsByName = Dictionary(groupsByID.values.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })

        var resolvedGroups: [UUID: ProjectGroup] = [:]
        for exported in schema.projectGroups ?? [] {
            let group: ProjectGroup
            if let existing = groupsByID[exported.id] {
                group = existing
            } else if let existing = groupsByName[exported.name] {
                group = existing
            } else {
                group = ProjectGroup(name: exported.name)
                group.id = exported.id
                context.insert(group)
            }
            if group.name != exported.name {
                groupsByName[group.name] = nil
            }
            group.name = exported.name
            group.createdAt = exported.createdAt
            if let isArchived = exported.isArchived { group.isArchived = isArchived }
            groupsByID[group.id] = group
            groupsByName[group.name] = group
            resolvedGroups[exported.id] = group
        }

        var projectsByID = mode == .replace ? [:] : try fetchByID(Project.self, id: \.id)
        var tasksByID = mode == .replace ? [:] : try fetchByID(Task.self, id: \.id)
        var entriesByID = mode == .replace ? [:] : try fetchByID(TimeEntry.self, id: \.id)

        for exportedProject in schema.projects {
            let project: Project
            if let existing = projectsByID[exportedProject.id] {
                project = existing
            } else {
                project = Project(name: exportedProject.name)
                project.id = exportedProject.id
                context.insert(project)
                projectsByID[project.id] = project
            }
            project.name = exportedProject.name
            project.sortOrder = exportedProject.sortOrder
            project.isArchived = exportedProject.isArchived
            project.createdAt = exportedProject.createdAt
            project.updatedAt = exportedProject.updatedAt
            // Fall back to a store group by id if the file references one it didn't list.
            // A version 2 file knows nothing about groups, so it leaves them alone.
            if let groupIDs = exportedProject.projectGroupIDs {
                project.projectGroups = groupIDs.compactMap { resolvedGroups[$0] ?? groupsByID[$0] }
            }

            for exportedTask in exportedProject.tasks {
                let task: Task
                if let existing = tasksByID[exportedTask.id] {
                    task = existing
                } else {
                    task = Task(name: exportedTask.name, project: project)
                    task.id = exportedTask.id
                    context.insert(task)
                    tasksByID[task.id] = task
                }
                task.name = exportedTask.name
                task.status = TaskStatus(rawValue: exportedTask.status) ?? .active
                task.createdAt = exportedTask.createdAt
                task.updatedAt = exportedTask.updatedAt
                task.project = project
                // Fall back to a store facet by id if the file references one it didn't list.
                task.facets = exportedTask.facetIDs.compactMap { resolvedFacets[$0] ?? facetsByID[$0] }

                for exportedEntry in exportedTask.timeEntries {
                    let entry: TimeEntry
                    let isNew: Bool
                    if let existing = entriesByID[exportedEntry.id] {
                        entry = existing
                        isNew = false
                    } else {
                        entry = TimeEntry(startDate: exportedEntry.startDate, task: task)
                        entry.id = exportedEntry.id
                        context.insert(entry)
                        entriesByID[entry.id] = entry
                        isNew = true
                    }
                    if let endDate = exportedEntry.endDate {
                        entry.startDate = exportedEntry.startDate
                        entry.endDate = endDate
                    } else if isNew {
                        // An import never starts a timer: an entry that was running when the file
                        // was written ends at the export, the last moment it is known to have run.
                        entry.endDate = max(schema.exportedAt, exportedEntry.startDate)
                    }
                    // Otherwise the store knows better than the file: the entry has been stopped
                    // (and maybe edited) since the export, or is still running. Keep its times.
                    entry.createdAt = exportedEntry.createdAt
                    entry.task = task
                }
            }
        }
    }

    // MARK: - Helpers

    private func fetchByID<M: PersistentModel>(_ type: M.Type, id: KeyPath<M, UUID>) throws -> [UUID: M] {
        var result: [UUID: M] = [:]
        for model in try context.fetch(FetchDescriptor<M>()) {
            result[model[keyPath: id]] = model
        }
        return result
    }
}
