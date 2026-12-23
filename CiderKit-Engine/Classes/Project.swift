import Foundation
import os

public enum ProjectErrors: String, Error {
    case notProjectFolder = "Not project folder"
}

public struct Project: Sendable {

    private static let currentProject: OSAllocatedUnfairLock<Project?> = OSAllocatedUnfairLock(initialState: nil)
    public static var current: Project? { currentProject.withLock { $0 } }

    public let projectRoot: URL
    public let settings: ProjectSettings
    
    public let atlasesDirectoryURL: URL
    public let databasesDirectoryURL: URL
    public let mapsDirectoryURL: URL
    public let materialDatabasesDirectoryURL: URL
    public let assetsDatabasesDirectoryURL: URL
    public let styleSheetsDirectoryURL: URL
    public let texturesDirectoryURL: URL
    public let userInterfaceDirectoryURL: URL

    private init(projectRoot: URL) throws {
        self.projectRoot = projectRoot

        let projectSettingsFileURL = URL(fileURLWithPath: "Settings/project.cksettings", relativeTo: projectRoot)
        do {
            settings = try Functions.load(projectSettingsFileURL)
        }
        catch {
            throw ProjectErrors.notProjectFolder
        }

        atlasesDirectoryURL = URL(fileURLWithPath: "Atlases", isDirectory: true, relativeTo: projectRoot)
        mapsDirectoryURL = URL(fileURLWithPath: "Maps", isDirectory: true, relativeTo: projectRoot)
        styleSheetsDirectoryURL = URL(fileURLWithPath: "StyleSheets", isDirectory: true, relativeTo: projectRoot)
        texturesDirectoryURL = URL(fileURLWithPath: "Textures", isDirectory: true, relativeTo: projectRoot)
        userInterfaceDirectoryURL = URL(fileURLWithPath: "UI", isDirectory: true, relativeTo: projectRoot)
        databasesDirectoryURL = URL(fileURLWithPath: "Databases", isDirectory: true, relativeTo: projectRoot)
        materialDatabasesDirectoryURL = URL(fileURLWithPath: "Materials", isDirectory: true, relativeTo: databasesDirectoryURL)
        assetsDatabasesDirectoryURL = URL(fileURLWithPath: "Assets", isDirectory: true, relativeTo: databasesDirectoryURL)
    }
    
    public static func open(at url: URL) throws -> Project {
        let loadedProject = try Project(projectRoot: url)
        currentProject.withLock({ $0 = loadedProject })
        return loadedProject
    }
    
}
