import Foundation

struct ExportSchema: Codable {
    /// Bumped to 2 when the schema gained facets and the previously dropped
    /// project/task/entry fields (sortOrder, isArchived, updatedAt, createdAt).
    /// Bumped to 3 when the schema gained project groups.
    /// Bumped to 4 when facets and project groups gained isArchived.
    static let version = 4

    let version: Int
    let exportedAt: Date
    let facets: [ExportFacet]
    let projectGroups: [ExportProjectGroup]
    let projects: [ExportProject]

    struct ExportFacet: Codable {
        let id: UUID
        let name: String
        let createdAt: Date
        let isArchived: Bool
    }

    struct ExportProjectGroup: Codable {
        let id: UUID
        let name: String
        let createdAt: Date
        let isArchived: Bool
    }

    struct ExportProject: Codable {
        let id: UUID
        let name: String
        let sortOrder: Int
        let isArchived: Bool
        let createdAt: Date
        let updatedAt: Date
        /// References into the top-level `projectGroups` list (the Project<->ProjectGroup many-to-many).
        let projectGroupIDs: [UUID]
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

// Backups made before version 4 have no isArchived on facets and groups; read those as not archived.
// Declared in extensions so the structs keep their memberwise initialisers.
extension ExportSchema.ExportFacet {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            name: try c.decode(String.self, forKey: .name),
            createdAt: try c.decode(Date.self, forKey: .createdAt),
            isArchived: try c.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        )
    }
}

extension ExportSchema.ExportProjectGroup {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            name: try c.decode(String.self, forKey: .name),
            createdAt: try c.decode(Date.self, forKey: .createdAt),
            isArchived: try c.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        )
    }
}
