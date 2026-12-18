import CiderKit_Engine
import CoreGraphics

protocol AssetElementViewDelegate: AnyObject {
    
    func getCurrentAnimationKey(trackType: AssetAnimationTrackType, for elementUUID: UUID) -> AssetAnimationKey?
    func set(currentAnimationKey key: AssetAnimationKey, trackType: AssetAnimationTrackType, for elementUUID: UUID)
    func update(element: any AssetElement)

    func elementView(_ view: any AssetElementView, assetWFootprintChanged footprint: Int)
    func elementView(_ view: any AssetElementView, assetHFootprintChanged footprint: Int)

    func elementView(_ view: any AssetElementView, nameChanged newName: String)

}
