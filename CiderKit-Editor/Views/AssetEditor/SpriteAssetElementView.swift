import AppKit
import CiderKit_Engine
import CoreGraphics

public class SpriteAssetElementView : BaseAssetElementView<SpriteAssetElement>, @MainActor LabelledColorWellDelegate, @MainActor FloatSliderDelegate {

    private let xWorldOffsetField: FloatField
    private let yWorldOffsetField: FloatField
    private let zWorldOffsetField: FloatField

    private let xWorldSizeField: FloatField
    private let yWorldSizeField: FloatField
    private let zWorldSizeField: FloatField

    private let spriteField: NSTextField
    private let selectSpriteButton: NSButton
    private let removeSpriteButton: NSButton
    
    private let xAnchorField: FloatField
    private let yAnchorField: FloatField
    
    private let colorWell: LabelledColorWell
    private let colorBlendField: FloatSlider
    
    required init(assetDescription: AssetDescription, element: SpriteAssetElement) {
        xWorldOffsetField = FloatField(title: "X", step: 0.1)
        yWorldOffsetField = FloatField(title: "Y", step: 0.1)
        zWorldOffsetField = FloatField(title: "Z", step: 0.1)
        
        xWorldSizeField = FloatField(title: "X", minValue: 0, step: 0.1)
        yWorldSizeField = FloatField(title: "Y", minValue: 0, step: 0.1)
        zWorldSizeField = FloatField(title: "Z", minValue: 0, step: 0.1)
        
        spriteField = NSTextField(string: "None")
        spriteField.isEditable = false
        spriteField.isBezeled = true
        selectSpriteButton = NSButton(title: "Select sprite...", target: nil, action: #selector(Self.selectSprite))
        removeSpriteButton = NSButton(title: "Remove", target: nil, action: #selector(Self.removeSprite))
        
        xAnchorField = FloatField(title: "X", step: 0.1)
        yAnchorField = FloatField(title: "Y", step: 0.1)
        
        colorWell = LabelledColorWell(title: "Color")
        colorBlendField = FloatSlider(title: "Color Blend")

        super.init(assetDescription: assetDescription, element: element)
        
        xWorldOffsetField.delegate = self
        yWorldOffsetField.delegate = self
        zWorldOffsetField.delegate = self
        
        xWorldSizeField.delegate = self
        yWorldSizeField.delegate = self
        zWorldSizeField.delegate = self
        
        selectSpriteButton.target = self
        removeSpriteButton.target = self

        xAnchorField.delegate = self
        yAnchorField.delegate = self
        
        colorWell.delegate = self
        colorBlendField.delegate = self
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func getAdditionalElementViews() -> [NSView] {
        var additionalViews = super.getAdditionalElementViews()
        
        let worldOffsetRow = NSStackView(orientation: .horizontal, views: [xWorldOffsetField, yWorldOffsetField, zWorldOffsetField])
        let worldSizeRow = NSStackView(orientation: .horizontal, views: [xWorldSizeField, yWorldSizeField, zWorldSizeField])
        let anchorRow = NSStackView(orientation: .horizontal, views: [xAnchorField, yAnchorField])
        
        let buttonRow = NSStackView(orientation: .horizontal, views: [selectSpriteButton, removeSpriteButton])
        
        additionalViews.append(contentsOf: [
            VSpacer(), InspectorHeader(title: "Volume World Offset"), worldOffsetRow,
            VSpacer(), InspectorHeader(title: "Volume World Size"), worldSizeRow,
            VSpacer(), InspectorHeader(title: "Sprite"), spriteField, buttonRow,
            VSpacer(), InspectorHeader(title: "Anchor Point"), anchorRow,
            VSpacer(), colorWell, colorBlendField
        ])
        
        return additionalViews
    }
    
    override func updateForCurrentElement(snapshot: AssetElementAnimationSnapshot? = nil) {
        guard let element, let assetDescription, let animationControlDelegate else {
            super.updateForCurrentElement(snapshot: nil)
            return
        }
        
        let animationSnapshot = snapshot ?? assetDescription.getAnimationSnapshot(for: element.uuid, in: animationControlDelegate.currentAnimationName, at: animationControlDelegate.currentAnimationFrame)
        super.updateForCurrentElement(snapshot: animationSnapshot)
        
        if !element.isRoot {
            xWorldOffsetField.value = animationSnapshot.get(trackType: .xVolumeWorldOffset)
            yWorldOffsetField.value = animationSnapshot.get(trackType: .yVolumeWorldOffset)
            zWorldOffsetField.value = animationSnapshot.get(trackType: .zVolumeWorldOffset)
            
            xWorldSizeField.value = animationSnapshot.get(trackType: .xVolumeWorldSize)
            yWorldSizeField.value = animationSnapshot.get(trackType: .yVolumeWorldSize)
            zWorldSizeField.value = animationSnapshot.get(trackType: .zVolumeWorldSize)
            
            if
                let spriteLocatorDescription: String = animationSnapshot.get(trackType: .sprite),
                let spriteLocator: SpriteLocator = SpriteLocator(description: spriteLocatorDescription)
            {
                spriteField.stringValue = spriteLocator.description
                removeSpriteButton.isEnabled = true;
            }
            else {
                spriteField.stringValue = "None"
                removeSpriteButton.isEnabled = false
            }

            xAnchorField.value = animationSnapshot.get(trackType: .xAnchorPoint)
            yAnchorField.value = animationSnapshot.get(trackType: .yAnchorPoint)
            
            colorWell.color = animationSnapshot.get(trackType: .color)
            colorBlendField.value = animationSnapshot.get(trackType: .colorBlendFactor)
        }
    }
    
    @objc
    private func selectSprite() {
        let windowRect: CGRect = CGRect(x: 0, y: 0, width: 400, height: 600)

        let window = NSWindow(contentRect: windowRect, styleMask: [.resizable, .titled], backing: .buffered, defer: false)
        let selectorView = SpriteSelectorView()
        window.contentView = selectorView

        self.window?.beginSheet(window) { responseCode in
            if responseCode == .OK {
                if var element = self.element, let locator = selectorView.getResult(), let elementViewDelegate = self.elementViewDelegate {
                    self.spriteField.stringValue = locator.description
                    self.removeSpriteButton.isEnabled = true
                    
                    if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .sprite, for: element.uuid) {
                        key = key.mutated(withStringValue: locator.description)
                        elementViewDelegate.set(currentAnimationKey: key, trackType: .sprite, for: element.uuid)
                    }
                    else {
                        element.spriteLocator = locator
                        self.assetDescription!.replace(element: element.uuid, with: element)
                        self.element = element
                    }
                    self.updateElement()
                }
            }
        }
    }
    
    @objc
    private func removeSprite() {
        if var element, let elementViewDelegate {
            spriteField.stringValue = "None"
            removeSpriteButton.isEnabled = false
            
            if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .sprite, for: element.uuid) {
                key = key.mutated(withStringValue: "")
                elementViewDelegate.set(currentAnimationKey: key, trackType: .sprite, for: element.uuid)
            }
            else {
                element.spriteLocator = nil
                assetDescription!.replace(element: element.uuid, with: element)
                self.element = element
            }
            updateElement()
        }
    }
    
    func labelledColorWell(_ colorWell: LabelledColorWell, colorChanged color: CGColor) {
        if var element, let elementViewDelegate {
            if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .color, for: element.uuid) {
                key = key.mutated(withColorValue: color)
                elementViewDelegate.set(currentAnimationKey: key, trackType: .color, for: element.uuid)
            }
            else {
                element.color = color
                assetDescription!.replace(element: element.uuid, with: element)
                self.element = element
            }
            updateElement()
        }
    }
    
    func floatSlider(_ slider: FloatSlider, valueChanged newValue: Float) {
        if var element, let elementViewDelegate {
            if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .colorBlendFactor, for: element.uuid) {
                key = key.mutated(withFloatValue: newValue)
                elementViewDelegate.set(currentAnimationKey: key, trackType: .colorBlendFactor, for: element.uuid)
            }
            else {
                element.colorBlend = newValue
                assetDescription!.replace(element: element.uuid, with: element)
                self.element = element
            }
            updateElement()
        }
    }
    
    override func floatField(_ field: FloatField, valueChanged newValue: Float) {
        switch field {
        case xWorldOffsetField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .xVolumeWorldOffset, for: element.uuid) {
                    key = key.mutated(withFloatValue: xWorldOffsetField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .xVolumeWorldOffset, for: element.uuid)
                }
                else {
                    element.volumeWorldOffset.x = xWorldOffsetField.value
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        case yWorldOffsetField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .yVolumeWorldOffset, for: element.uuid) {
                    key = key.mutated(withFloatValue: yWorldOffsetField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .yVolumeWorldOffset, for: element.uuid)
                }
                else {
                    element.volumeWorldOffset.y = yWorldOffsetField.value
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        case zWorldOffsetField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .zVolumeWorldOffset, for: element.uuid) {
                    key = key.mutated(withFloatValue: zWorldOffsetField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .zVolumeWorldOffset, for: element.uuid)
                }
                else {
                    element.volumeWorldOffset.z = zWorldOffsetField.value
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        case xWorldSizeField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .xVolumeWorldSize, for: element.uuid) {
                    key = key.mutated(withFloatValue: xWorldSizeField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .xVolumeWorldSize, for: element.uuid)
                }
                else {
                    element.volumeWorldSize.x = xWorldSizeField.value
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        case yWorldSizeField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .yVolumeWorldSize, for: element.uuid) {
                    key = key.mutated(withFloatValue: yWorldSizeField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .yVolumeWorldSize, for: element.uuid)
                }
                else {
                    element.volumeWorldSize.y = yWorldSizeField.value
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        case zWorldSizeField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .zVolumeWorldSize, for: element.uuid) {
                    key = key.mutated(withFloatValue: zWorldSizeField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .zVolumeWorldSize, for: element.uuid)
                }
                else {
                    element.volumeWorldSize.z = zWorldSizeField.value
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        case xAnchorField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .xAnchorPoint, for: element.uuid) {
                    key = key.mutated(withFloatValue: xAnchorField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .xAnchorPoint, for: element.uuid)
                }
                else {
                    element.anchorPoint.x = CGFloat(xAnchorField.value)
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        case yAnchorField:
            if var element, let elementViewDelegate {
                if var key = elementViewDelegate.getCurrentAnimationKey(trackType: .yAnchorPoint, for: element.uuid) {
                    key = key.mutated(withFloatValue: yAnchorField.value)
                    elementViewDelegate.set(currentAnimationKey: key, trackType: .yAnchorPoint, for: element.uuid)
                }
                else {
                    element.anchorPoint.y = CGFloat(yAnchorField.value)
                    assetDescription!.replace(element: element.uuid, with: element)
                    self.element = element
                }
                updateElement()
            }
            
        default:
            super.floatField(field, valueChanged: newValue)
        }
    }
    
}
