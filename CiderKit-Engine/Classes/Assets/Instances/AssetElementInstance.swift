import SpriteKit

@MainActor
public protocol AssetElementInstance: AnyObject {

    associatedtype Element: AssetElement

    var uuid: UUID { get }

    var element: SendableRef<Element> { get }
    var elementUUID: UUID { get }

    var parent: any AssetElementInstance? { get set }
    var children: [any AssetElementInstance] { get set }
    var assetInstance: AssetInstance? { get }

    var node: SKNode? { get set }

    var absoluteWorldOffset: WorldPosition { get }
    var horizontalFlipCountInAncestors: Int { get }
    var boundingBox: AssetBoundingBox? { get }

    func addChild(_ child: any AssetElementInstance)
    func removeFromParent()
    func updateHierarchyDependentProperties()

    func createNode(baseNode: SKNode?, atWorldPosition worldPosition: WorldPosition)
    func buildSKActions(for track: AssetAnimationTrack, from key1: AssetAnimationKey, to key2: AssetAnimationKey, duration: TimeInterval) -> [SKAction]?
    func buildSKActions(with combinedTracks: [AssetAnimationTrackType: AssetAnimationTrack], expectedDuration: TimeInterval) -> [SKAction]

    func getElementInstances<TResult>(options: GetElementInstancesOptions) -> [TResult] where TResult: AssetElementInstance

    func update(animationSnapshot: AssetElementAnimationSnapshot?)
    func applyDefaults()
    func resetAllOverriddenValues(options: ResetOverriddenValuesOptions)

}

public extension AssetElementInstance {

    var elementUUID: UUID { element.uuid }

    func createNode(atWorldPosition worldPosition: WorldPosition) {
        createNode(baseNode: nil, atWorldPosition: worldPosition)
    }

}
