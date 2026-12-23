import Foundation

public struct ProjectSettings: Codable, Sendable {
    public let targetResolutionWidth: Int
    public let targetResolutionHeight: Int
    
    let styleSheets: [String]?
    
    let startMap: String?
    
    public let preloadedAtlases: [String:String]
    public let preloadedMaterialDatabases: [String]
    
    public var startMapURL: URL? {
        guard
            let currentProject = Project.current,
            let startMap = startMap
        else {
            return nil
        }
        return URL(fileURLWithPath: "Maps/\(startMap).ckmap", relativeTo: currentProject.projectRoot)
    }
    
    public init() {
        targetResolutionWidth = 640
        targetResolutionHeight = 360
        
        styleSheets = nil
        
        startMap = nil
        
        preloadedAtlases = [:]
        preloadedMaterialDatabases = []
    }
}
