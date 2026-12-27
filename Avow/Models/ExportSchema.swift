import Foundation

struct ExportSchema: Codable {
    /// Bumped to 2 when the schema gained facets and the previously dropped
    /// project/task/entry fields (sortOrder, isArchived, updatedAt, createdAt).
    /// Bumped to 3 when the schema gained project groups.
    /// Bumped to 4 when facets and project groups gained isArchived.
    static let version = 4
    /// Version 1 (Avow 0.1) lacks too many fields to read.
    static let oldestReadableVersion = 2

    let version: Int
    let exportedAt: Date
    let facets: [ExportFacet]
    /// nil in files older than version 3.
    let projectGroups: [ExportProjectGroup]?
    let projects: [ExportProject]

    /// False if the file lacks group data or archived states its version should have. Such a file is
    /// damaged; reading it as "no groups" or "not archived" would lose them in a Replace.
    var hasFieldsOfItsVersion: Bool {
        if version >= 3, projectGroups == nil || projects.contains(where: { $0.projectGroupIDs == nil }) {
            return false
        }
        if version >= 4, facets.contains(where: { $0.isArchived == nil })
            || (projectGroups ?? []).contains(where: { $0.isArchived == nil }) {
            return false
        }
        return true
    }

    struct ExportFacet: Codable {
        let id: UUID
        let name: String
        let createdAt: Date
        /// nil in files older than version 4.
        let isArchived: Bool?
    }

    struct ExportProjectGroup: Codable {
        let id: UUID
        let name: String
        let createdAt: Date
        /// nil in files older than version 4.
        let isArchived: Bool?
    }

    struct ExportProject: Codable {
        let id: UUID
        let name: String
        let sortOrder: Int
        let isArchived: Bool
        let createdAt: Date
        let updatedAt: Date
        /// References into the top-level `projectGroups` list (the Project<->ProjectGroup many-to-many).
        /// nil in files older than version 3.
        let projectGroupIDs: [UUID]?
        let tasks: [ExportTask]
    }

    struct ExportTask: Codable {
        let id: UUID
        let name: String
        let status: String
        let createdAt: Date
        let updatedAt: Date
        /// References into the top-level `facets` list (the Task<->Facet many-to-many).
        let facetIDs: [UUID]
        let timeEntries: [ExportTimeEntry]
    }

    struct ExportTimeEntry: Codable {
        let id: UUID
        let startDate: Date
        let endDate: Date?
        let createdAt: Date
    }
}
