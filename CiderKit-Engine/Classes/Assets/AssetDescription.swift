import SpriteKit

public struct AssetDescription: Identifiable, Encodable, Sendable {

    enum CodingKeys: String, CodingKey {
        case uuid
        case name
        case type
        case rootElement = "root"
        case animations
        case position = "pos"
        case footprint
    }
    
    public var id: UUID { uuid }

    public let databaseKey: String
    public private(set) var uuid: UUID
    public var name: String
    
    public var rootElement: TransformAssetElement

    public var footprint: SIMD2<UInt32>
    
    public var animations: [String: AssetAnimation] = [:]
    
    public var position: WorldPosition { rootElement.worldOffset }
    
    public var locator: AssetLocator { AssetLocator(databaseKey: databaseKey, assetUUID: uuid) }
    
    public init(name: String, databaseKey: String) {
        uuid = UUID()
        self.name = name
        self.databaseKey = databaseKey

        footprint = SIMD2<UInt32>(1, 1)
        
        rootElement = TransformAssetElement(name: "root")
    }

    init(from container: KeyedDecodingContainer<CodingKeys>, within databaseKey: String) throws {
        self.databaseKey = databaseKey

        uuid = try container.decode(UUID.self, forKey: .uuid)
        name = try container.decode(String.self, forKey: .name)
        footprint = (try container.decodeIfPresent(SIMD2<UInt32>.self, forKey: .footprint)) ?? SIMD2(1, 1)
        rootElement = try container.decode(TransformAssetElement.self, forKey: .rootElement)
        
        if container.contains(.animations) {
            let animationsContainer = try container.nestedContainer(keyedBy: StringCodingKey.self, forKey: .animations)
            for key in animationsContainer.allKeys {
                let animation = try animationsContainer.decode(AssetAnimation.self, forKey: key)
                animations[key.stringValue] = animation
            }
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(uuid, forKey: .uuid)
        try container.encode(name, forKey: .name)
        try container.encode(footprint, forKey: .footprint)
        try container.encode(rootElement, forKey: .rootElement)

        if !animations.isEmpty {
            var animationsContainer = container.nestedContainer(keyedBy: StringCodingKey.self, forKey: .animations)
            for (animationName, animation) in animations {
                try animationsContainer.encode(animation, forKey: StringCodingKey(stringValue: animationName)!)
            }
        }
    }
    
    @MainActor
    public func instantiate() -> AssetInstance {
        AssetInstance(assetDescription: self, horizontallyFlipped: false)
    }
    
    public func getElement(uuid: UUID) -> any AssetElement? { rootElement.getElement(uuid: uuid) }
    
    public func getElementOrder(uuid: UUID) -> Int? { rootElement.getElementRelativeOrder(uuid: uuid) }
    
    public func hasAnimation(named animationName: String) -> Bool { animations[animationName] != nil }
    
    public func hasAnimationTrack(_ type: AssetAnimationTrackType, for elementUUID: UUID, in animationName: String) -> Bool {
        animations[animationName]?.hasAnimationTrack(type, for: elementUUID) ?? false
    }
    
    public func getAnimationKey(trackType: AssetAnimationTrackType, for elementUUID: UUID, in animationName: String, at frame: UInt) -> AssetAnimationKey? {
        guard let animation = animations[animationName] else { return nil }
        
        let trackIdentifier = AssetAnimationTrackIdentifier(elementUUID: elementUUID, type: trackType)
        return animation.animationTracks[trackIdentifier]?.getKey(at: frame)
    }

    public mutating func set(animationKey: AssetAnimationKey, trackType: AssetAnimationTrackType, for elementUUID: UUID, in animationName: String) {
        guard var animation = animations[animationName] else { return }

        let trackIdentifier = AssetAnimationTrackIdentifier(elementUUID: elementUUID, type: trackType)
        guard var animationTrack = animation.animationTracks[trackIdentifier] else { return }

        try! animationTrack.addOrReplace(key: animationKey)
        animation.animationTracks[trackIdentifier] = animationTrack
        animations[animationName] = animation
    }

    public mutating func removeKey(at frame: UInt, trackType: AssetAnimationTrackType, for elementUUID: UUID, in animationName: String) {
        guard var animation = animations[animationName] else { return }

        let trackIdentifier = AssetAnimationTrackIdentifier(elementUUID: elementUUID, type: trackType)
        guard var animationTrack = animation.animationTracks[trackIdentifier] else { return }

        animationTrack.removeKey(at: frame)
        animation.animationTracks[trackIdentifier] = animationTrack
        animations[animationName] = animation
    }

    public func isElementAnimated(_ elementUUID: UUID, in animationName: String? = nil) -> Bool {
        if let animationName, let animation = animations[animationName] {
            for (identifier, track) in animation.animationTracks {
                if identifier.elementUUID == elementUUID && track.hasAnyKey {
                    return true
                }
            }
        }
        return false
    }
    
    public func getAnimationSnapshot(for elementUUID: UUID, in animationName: String?, at frame: UInt) -> AssetElementAnimationSnapshot {
        let element = getElement(uuid: elementUUID)!
        return getAnimationSnapshot(for: element, in: animationName, at: frame)
    }
    
    public func getAnimationSnapshot(for element: any AssetElement, in animationName: String?, at frame: UInt) -> AssetElementAnimationSnapshot {
        var animatedValues = [AssetAnimationTrackType: Any]()
        
        if let animationName, let animation = animations[animationName] {
            for (identifier, track) in animation.animationTracks {
                if track.hasAnyKey && identifier.elementUUID == element.uuid {
                    animatedValues[identifier.trackType] = track.getValue(at: frame)
                }
            }
        }
        
        return AssetElementAnimationSnapshot(frame: frame, element: element, animatedValues: animatedValues)
    }
    
    public func canAddAsset(_ locator: AssetLocator) -> Bool {
        guard let addedAssetDescription = locator.assetDescription else { return false }
        
        if addedAssetDescription.uuid == uuid {
            return false
        }
        
        let referencedAssets = addedAssetDescription.getReferencedAssets(from: addedAssetDescription.rootElement)
        return referencedAssets.allSatisfy { self.canAddAsset($0) }
    }
    
    private func getReferencedAssets(from element: any AssetElement) -> Set<AssetLocator> {
        var references = Set<AssetLocator>()
        
        if let referenceElement = element as? ReferenceAssetElement, let reference = referenceElement.assetLocator {
            references.insert(reference)
        }
        
        for child in element.children {
            let childReferences = getReferencedAssets(from: child.ref)
            references.formUnion(childReferences)
        }
        
        return references
    }

    public mutating func replace(element uuid: UUID, with newElement: any AssetElement) {
        rootElement.replaceInChildren(elementUUID: uuid, newElement: newElement)
    }

    public mutating func remove(element uuid: UUID) {
        rootElement.removeInChildren(elementUUID: uuid)
    }

}
