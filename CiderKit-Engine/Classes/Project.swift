import Foundation

public enum ProjectErrors: String, Error {
    case notProjectFolder = "Not project folder"
}

open class Project {

    public static var current: Project? = nil
    
    public let projectRoot: URL
    public let settings: ProjectSettings
    
    public var atlasesDirectoryURL: URL { URL(fileURLWithPath: "Atlases", isDirectory: true, relativeTo: projectRoot) }
    public var databasesDirectoryURL: URL { URL(fileURLWithPath: "Databases", isDirectory: true, relativeTo: projectRoot) }
    public var mapsDirectoryURL: URL { URL(fileURLWithPath: "Maps", isDirectory: true, relativeTo: projectRoot) }
    public var materialDatabasesDirectoryURL: URL { URL(fileURLWithPath: "Materials", isDirectory: true, relativeTo: databasesDirectoryURL) }
    public var assetsDatabasesDirectoryURL: URL { URL(fileURLWithPath: "Assets", isDirectory: true, relativeTo: databasesDirectoryURL) }
    public var styleSheetsDirectoryURL: URL { URL(fileURLWithPath: "StyleSheets", isDirectory: true, relativeTo: projectRoot) }
    public var texturesDirectoryURL: URL { URL(fileURLWithPath: "Textures", isDirectory: true, relativeTo: projectRoot) }
    public var userInterfaceDirectoryURL: URL { URL(fileURLWithPath: "UI", isDirectory: true, relativeTo: projectRoot) }
    
    private init(projectRoot: URL) throws {
        self.projectRoot = projectRoot

        let projectSettingsFileURL = URL(fileURLWithPath: "Settings/project.cksettings", relativeTo: projectRoot)
        do {
            settings = try Functions.load(projectSettingsFileURL)
        }
        catch {
            throw ProjectErrors.notProjectFolder
        }
    }
    
    open class func open(at url: URL) throws -> Project {
        let loadedProject = try Project(projectRoot: url)
        current = loadedProject
        return loadedProject
    }
    
}
