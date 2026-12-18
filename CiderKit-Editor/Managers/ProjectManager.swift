import Foundation
import AppKit
import CiderKit_Engine

enum ProjectManagerErrors: String, Error {
    case unableToCreateSettingsFolder = "Unable to create Settings folder"
    case unableToCreateProjectSettings = "Unable to create project settings"
}

struct RecentProject: Identifiable {
    let id = UUID()
    let url: URL
}

public extension NSNotification.Name {
    static let projectClosed = Self.init(rawValue: "ckProjectClosed")
    static let projectOpened = Self.init(rawValue: "ckProjectOpened")
}

@MainActor
class ProjectManager: ObservableObject {
    @Published var recentProjects: [RecentProject]
    
    fileprivate static var singleInstance: ProjectManager? = nil
    static var `default`: ProjectManager {
        if singleInstance == nil {
            singleInstance = ProjectManager()
        }
        return singleInstance!
    }
    
    private init() {
        recentProjects = []

        for url in NSDocumentController.shared.recentDocumentURLs {
            if url.isFileURL {
                let isReachable: Bool = (try? url.checkResourceIsReachable()) ?? false
                if isReachable {
                    recentProjects.append(RecentProject(url: url))
                }
            }
        }
    }
    
    class func openProject(at url: URL) throws {
        NotificationCenter.default.post(name: .projectClosed, object: nil)
        
        let project = try Project.open(at: url)

        try AssetDatabases.initAssetDatabases(project: project)
        try Atlases.preload(atlases: project.settings.preloadedAtlases, relativeURL: project.atlasesDirectoryURL, texturesRelativeURL: project.texturesDirectoryURL)
        try MaterialRegistry.preload(materialDatabases: project.settings.preloadedMaterialDatabases, relativeURL: project.materialDatabasesDirectoryURL)

        NotificationCenter.default.post(name: .projectOpened, object: nil)
        
        var found = false
        for recent in Self.default.recentProjects {
            if recent.url == url {
                found = true
                break
            }
        }
        if !found {
            NSDocumentController.shared.noteNewRecentDocumentURL(url)
            Self.default.recentProjects.append(RecentProject(url: url))
        }
    }
    
    class func createNewProject(at url: URL) throws {
        let directoryContents = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [])
        if !directoryContents.isEmpty {
            let notEmptyAlert = NSAlert()
            notEmptyAlert.messageText = "Selector folder is not empty.\nAre you sure you want to continue?"
            notEmptyAlert.informativeText = "Confirmation"
            notEmptyAlert.alertStyle = .warning
            notEmptyAlert.addButton(withTitle: "Yes")
            notEmptyAlert.addButton(withTitle: "No")
            if notEmptyAlert.runModal() != .alertFirstButtonReturn {
                return
            }
        }
        
        let foldersToCreate = [ "Databases/Assets", "Settings", "Maps", "Materials", "Music", "Sounds", "Textures" ]
        do {
            for folder in foldersToCreate {
                let folderURL = URL(fileURLWithPath: folder, isDirectory: true, relativeTo: url)
                try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            }
        }
        catch {
            throw ProjectManagerErrors.unableToCreateSettingsFolder
        }
        
        let settingsFolderURL = URL(fileURLWithPath: "Settings", isDirectory: true, relativeTo: url)
        let projectSettingsFileURL = URL(fileURLWithPath: "project.cksettings", relativeTo: settingsFolderURL)
        let projectSettings = ProjectSettings()
        do {
            try EditorFunctions.save(projectSettings, to: projectSettingsFileURL, prettyPrint: true)
        }
        catch {
            throw ProjectManagerErrors.unableToCreateProjectSettings
        }
        
        try openProject(at: url)
    }
}
