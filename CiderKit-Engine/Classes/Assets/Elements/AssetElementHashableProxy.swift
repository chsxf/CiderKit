public struct AssetElementHashableProxy: Hashable {

    public let assetElement: any AssetElement

    public init(element: any AssetElement) {
        self.assetElement = element
    }

    public func hash(into hasher: inout Hasher) {
        return self.assetElement.hash(into: &hasher)
    }

    public static func == (lhs: borrowing AssetElementHashableProxy, rhs: borrowing AssetElementHashableProxy) -> Bool {
        return lhs.assetElement.uuid == rhs.assetElement.uuid
    }

}
