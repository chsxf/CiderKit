import SpriteKit

public enum AssetInstanceErrors: Error {
    
    case duplicateUUID
    case unknownUUID
    
}

open class AssetInstance : TransformAssetElementInstance {
    
    public let placement: AssetPlacement
    public let assetDescription: AssetDescription
    
    private var currentWorldPosition: WorldPosition
    public var worldPosition: WorldPosition {
        get { currentWorldPosition }
        set {
            if currentWorldPosition != newValue {
                currentWorldPosition = newValue
            }
        }
    }

    private var interactiveFlag = false
    public var interactive: Bool {
        get { parent?.assetInstance?.interactive ?? interactiveFlag }
        
        set {
            if parent == nil {
                interactiveFlag = newValue
            }
        }
    }
    
    public var currentAnimationName: OverridableValue<String?> {
        didSet {
            updateAll(applyDefaults: true)
        }
    }
    
    public var currentFrame: OverridableValue<UInt> {
        didSet {
            updateAll(applyDefaults: false)
        }
    }
    
    public var name: String { placement.name }

    public override var absoluteWorldOffset: WorldPosition { parent?.absoluteWorldOffset ?? (worldPosition + adjustedCurrentWorldOffset) }
    public let offsetByWorldPosition: Bool

    public override var horizontallyFlippedBySelf: Bool { placement.horizontallyFlipped || super.horizontallyFlippedBySelf }
    
    private var elementInstancesByUUID: [UUID: any AssetElementInstance] = [:]
    private var referenceElementInstancesByUUID: [UUID: ReferenceAssetElementInstance] = [:]

    private var notificationTask: Task<Void, Never>? = nil

    public subscript(element: any AssetElement) -> any AssetElementInstance? { elementInstancesByUUID[element.uuid] }

    public convenience init(assetDescription: AssetDescription, horizontallyFlipped: Bool, atWorldPosition worldPosition: WorldPosition = WorldPosition(), offsetNodeByWorldPosition: Bool = true) {
        let placement = AssetPlacement(assetLocator: assetDescription.locator, horizontallyFlipped: horizontallyFlipped, position: worldPosition.mapPosition)
        self.init(placement: placement, offsetNodeByWorldPosition: offsetNodeByWorldPosition)!
    }
    
    public init?(placement: AssetPlacement, offsetNodeByWorldPosition: Bool = true) {
        guard let assetDescription = placement.assetLocator.assetDescription else { return nil }
        
        offsetByWorldPosition = offsetNodeByWorldPosition

        self.placement = placement
        self.assetDescription = assetDescription
        
        let worldPosition = placement.mapPosition.worldPosition
        currentWorldPosition = worldPosition

        interactiveFlag = placement.interactive

        currentAnimationName = OverridableValue(nil)
        currentFrame = OverridableValue(0)

        super.init(element: SendableRef(assetDescription.rootElement))
        
        createNode(atWorldPosition: worldPosition)
        node!.zPosition = 1
        
        elementInstancesByUUID[assetDescription.rootElement.uuid] = self
        
        let newWorldPosition = worldPosition + assetDescription.rootElement.worldOffset
        for child in assetDescription.rootElement.children {
            try! instantiateElement(element: child.ref, parent: self, atWorldPosition: newWorldPosition)
        }

        notificationTask = setupNotifications()
    }

    deinit {
        notificationTask?.cancel()
    }

    private func setupNotifications() -> Task<Void, Never> {
        return Task {
            await withThrowingTaskGroup { group in
                group.addTask {
                    let stream = await MainActor.run { self.placement.updated }
                    for await _ in stream {
                        try Task.checkCancellation()
                        await MainActor.run {
                            self.currentWorldPosition = self.placement.mapPosition.worldPosition
                        }
                    }
                }
            }
        }
    }

    private func instantiateElement(element: any AssetElement, parent: any AssetElementInstance, atWorldPosition worldPosition: WorldPosition) throws {
        guard elementInstancesByUUID[element.uuid] == nil else { throw AssetInstanceErrors.duplicateUUID }
        
        let elementInstance = element.instantiate()
        elementInstancesByUUID[element.uuid] = elementInstance
        if let referenceElementInstance = elementInstance as? ReferenceAssetElementInstance {
            referenceElementInstancesByUUID[element.uuid] = referenceElementInstance
        }
        parent.addChild(elementInstance)
        
        elementInstance.createNode(atWorldPosition: worldPosition)
        
        let newWorldPosition = worldPosition + element.worldOffset
        for child in element.children {
            try instantiateElement(element: child.ref, parent: elementInstance, atWorldPosition: newWorldPosition)
        }
    }
    
    public func instantiateElement(element: TransformAssetElement) throws {
        guard
            let parentElement = element.parent.ref,
            let parentElementInstance = elementInstancesByUUID[parentElement.uuid]
        else {
            throw AssetInstanceErrors.unknownUUID
        }
        
        try instantiateElement(element: element, parent: parentElementInstance, atWorldPosition: parentElementInstance.absoluteWorldOffset)
    }
    
    public func remove(element: TransformAssetElement) {
        self[element]?.removeFromParent()
    }
    
    public func remove(elementInstance: any AssetElementInstance) {
        elementInstancesByUUID[elementInstance.elementUUID] = nil
        referenceElementInstancesByUUID[elementInstance.elementUUID] = nil
    }
    
    @discardableResult
    public func playSKAction(_ action: SKAction, on element: TransformAssetElement) -> Bool {
        if let elementInstance = elementInstancesByUUID[element.uuid] {
            elementInstance.node?.run(action)
            return true
        }
        
        for (_, elementInstance) in referenceElementInstancesByUUID {
            if elementInstance.referencedAssetInstance?.playSKAction(action, on: element) ?? false {
                return true
            }
        }
        
        return false
    }
    
    public func killAllSKActions() {
        for (_, instance) in elementInstancesByUUID {
            instance.node?.removeAllActions()
        }
        
        for (_, elementInstace) in referenceElementInstancesByUUID {
            elementInstace.referencedAssetInstance?.killAllSKActions()
        }
    }
    
    public override func applyPosition(_ node: SKNode) {
        if offsetByWorldPosition {
            node.position = MapNode.worldToScene(currentWorldOffset.currentValue + worldPosition)
        }
        else {
            super.applyPosition(node)
        }
    }

    public final func applyAllDefaults() {
        for (_, instance) in elementInstancesByUUID {
            instance.applyDefaults()
        }
    }
    
    public final func applyDefaults(for element: TransformAssetElement) {
        elementInstancesByUUID[element.uuid]?.applyDefaults()
    }
    
    public func updateAll(applyDefaults: Bool) {
        if applyDefaults {
            self.applyAllDefaults()
        }
        
        guard
            let currentAnimationName = currentAnimationName.currentValue,
            let currentAnimation = assetDescription.animations[currentAnimationName]
        else { return }
        
        for elementUUID in currentAnimation.referenceElementUUIDs {
            if let instance = elementInstancesByUUID[elementUUID] {
                let animationSnapshot = assetDescription.getAnimationSnapshot(for: elementUUID, in: currentAnimationName, at: currentFrame.currentValue)
                instance.update(animationSnapshot: animationSnapshot)
            }
        }
        
        for (_, elementInstance) in referenceElementInstancesByUUID {
            elementInstance.referencedAssetInstance?.currentFrame.overriddenValue = currentFrame.currentValue
        }
    }
    
    public func updateElement(_ element: TransformAssetElement) {
        guard let instance = elementInstancesByUUID[element.uuid] else { return }
        
        let animationSnapshot = assetDescription.getAnimationSnapshot(for: element.uuid, in: currentAnimationName.currentValue, at: currentFrame.currentValue)
        instance.update(animationSnapshot: animationSnapshot)
    }
    
    public func getSKActionsByElement(in animationName: String, with expectedDuration: TimeInterval? = nil) -> [AssetElementHashableProxy: SKAction]? {
        guard let animationData = assetDescription.animations[animationName] else { return nil }

        var maxTrackDuration: TimeInterval = 0
        var elementProxies = Set<AssetElementHashableProxy>()
        for (identifier, track) in animationData.animationTracks {
            if track.hasAnyKey {
                let proxy = AssetElementHashableProxy(element: assetDescription.getElement(uuid: identifier.elementUUID)!)
                elementProxies.insert(proxy)
                if track.duration > maxTrackDuration {
                    maxTrackDuration = track.duration
                }
            }
        }
        
        let expectedDurationForActions = expectedDuration ?? maxTrackDuration
        var result = [AssetElementHashableProxy: SKAction]()
        for proxy in elementProxies {
            if let elementActions = getSKAction(for: proxy.assetElement, in: animationName, with: expectedDurationForActions) {
                result[proxy] = elementActions
            }
        }
        
        for (_, elementInstance) in referenceElementInstancesByUUID {
            if let actionsForElementInstance = elementInstance.getSKActionsByElement(with: expectedDurationForActions) {
                result.merge(actionsForElementInstance) { $1 }
            }
        }
        
        return result.isEmpty ? nil : result
    }
    
    public func getSKAction(for element: any AssetElement, in animationName: String, with expectedDuration: TimeInterval) -> SKAction? {
        guard
            let animation = assetDescription.animations[animationName],
            let elementInstance = self[element]
        else { return nil }

        var combinedTracks = [AssetAnimationTrackType: AssetAnimationTrack]()
                
        var actions = [SKAction]()
        for (identifier, track) in animation.animationTracks {
            if identifier.elementUUID == element.uuid {
                if element.combinedTrackTypes.contains(identifier.trackType) {
                    combinedTracks[identifier.trackType] = track
                }
                else {
                    if let trackAction = track.toSKAction(with: expectedDuration, for: elementInstance) {
                        actions.append(trackAction)
                    }
                }
            }
        }
        
        if !combinedTracks.isEmpty {
            actions.append(contentsOf: elementInstance.buildSKActions(with: combinedTracks, expectedDuration: expectedDuration))
        }
        
        return actions.isEmpty ? nil : SKAction.group(actions)
    }

    public override func resetAllOverriddenValues(options: ResetOverriddenValuesOptions = [.applyToChildren, .updateImmediately]) {
        var modifiedOptions = options
        modifiedOptions.remove(.updateImmediately)
        super.resetAllOverriddenValues(options: modifiedOptions)

        currentAnimationName.overriddenValue = nil
        currentFrame.overriddenValue = nil
    }

}
