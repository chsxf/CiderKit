import AppKit
import CiderKit_Engine

enum AssetElementViewErrors: Error {
    case wrongAssetElementType
}

protocol AssetElementView: AnyObject {

    associatedtype Element: AssetElement

    var assetDescription: AssetDescription? { get set }
    var element: Element? { get set }

    var elementViewDelegate: AssetElementViewDelegate? { get set }
    var animationControlDelegate: AssetAnimationControlDelegate? { get set }

    init(assetDescription: AssetDescription, element: Element)

    func asNSView() -> NSView

    static func createView(assetDescription: AssetDescription, element: any AssetElement) throws -> any AssetElementView

}
