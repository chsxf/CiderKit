public enum AssetElementViewTypeRegistryErrors: Error {
    
    case alreadyRegisterd
    case unknownType(name: String)
    
}

public final class AssetElementViewTypeRegistry {
    
    private static var registry: [String: any AssetElementView.Type] = [:]

    static var allRegistered: [any AssetElementView.Type] = [any AssetElementView.Type](registry.values)

    static func register(type: any AssetElementView.Type, named name: String) throws {
        guard registry[name] == nil else {
            throw AssetElementViewTypeRegistryErrors.alreadyRegisterd
        }
        
        registry[name] = type
    }
    
    static func get(named name: String) throws -> any AssetElementView.Type {
        guard let type = registry[name] else {
            throw AssetElementViewTypeRegistryErrors.unknownType(name: name)
        }
        return type
    }
    
    static func registerBuiltinTypes() {
        try! register(type: ReferenceAssetElementView.self, named: "reference")
        try! register(type: SpriteAssetElementView.self, named: "sprite")
        try! register(type: TransformAssetElementView.self, named: "transform")
    }
    
}
