import os

public enum AssetDatabaseErrors: String, Error {
    case assetDatabaseError = "Asset Database Error"
    case assetDatabaseAlreadyDefined = "Asset Database Already Defined"
    case defaultAssetDatabaseAlreadyDefined = "Default Asset Database Already Defined"
}

public final class AssetDatabases {

    private static let assetDatabasesLock: OSAllocatedUnfairLock<[String: AssetDatabase]> = OSAllocatedUnfairLock(initialState: [:])
    public static var assetDatabases: [String: AssetDatabase] {
        get { assetDatabasesLock.withLock { $0 } }
        set { assetDatabasesLock.withLock { $0 = newValue }}
    }

    public static var defaultAssetDatabase: AssetDatabase? {
        assetDatabase(forId: AssetDatabase.defaultDatabaseId)
    }

    public static func assetDatabase(forId id: String) -> AssetDatabase? {
        assetDatabases[id]
    }

    public static func initAssetDatabases(project: Project) throws {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: project.assetsDatabasesDirectoryURL.path, isDirectory: &isDirectory) && isDirectory.boolValue {
            do {
                let fileNameRE = try NSRegularExpression(pattern: "\\.ckassetdb$")

                let urls = try fileManager.contentsOfDirectory(at: project.assetsDatabasesDirectoryURL, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants])
                var defaultAssetDatabaseFound: Bool = false

                for url in urls {
                    let resourceValues = try url.resourceValues(forKeys: [.isDirectoryKey])
                    if resourceValues.isDirectory ?? false {
                        continue
                    }

                    let filename = url.lastPathComponent
                    if fileNameRE.firstMatch(in: filename, range: NSMakeRange(0, filename.count)) == nil {
                        continue
                    }

                    var assetDatabase: AssetDatabase = try Functions.load(url)
                    assetDatabase.sourceURL = url
                    if assetDatabases[assetDatabase.id] != nil {
                        throw AssetDatabaseErrors.assetDatabaseAlreadyDefined
                    }
                    assetDatabases[assetDatabase.id] = assetDatabase
                    if assetDatabase.isDefault {
                        if defaultAssetDatabaseFound {
                            throw AssetDatabaseErrors.defaultAssetDatabaseAlreadyDefined
                        }
                        defaultAssetDatabaseFound = true
                        assetDatabases[AssetDatabase.defaultDatabaseId] = assetDatabase
                    }
                }

                if !defaultAssetDatabaseFound {
                    if let first = assetDatabases.first {
                        assetDatabases[AssetDatabase.defaultDatabaseId] = first.value
                    }
                }
            }
            catch let e where e is ProjectErrors {
                throw e
            }
            catch {
                print(error)
                throw AssetDatabaseErrors.assetDatabaseError
            }
        }
    }

    public static func addOrReplace(asset: AssetDescription) {
        guard var database = assetDatabase(forId: asset.databaseKey) else { return }

        if let index = database.assets.firstIndex(where: { $0.uuid == asset.uuid }) {
            database.assets[index] = asset
        }
        else {
            database.assets.append(asset)
        }

        assetDatabases[asset.databaseKey] = database
    }

}
