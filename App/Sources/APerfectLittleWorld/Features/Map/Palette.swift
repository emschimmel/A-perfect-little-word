import AppKit
import GameCore
import SceneKit

enum VisualStyle: String, CaseIterable {
    case lowPoly, realistic, cartoon

    var label: String {
        switch self {
        case .lowPoly: return "Low-poly"
        case .realistic: return "Realistisch"
        case .cartoon: return "Cartoon"
        }
    }
}

enum Palette {
    enum WallFinish { case wood, brick, iron }

    static func wallFinish(for type: BuildingType) -> WallFinish? {
        switch type {
        case .woodGathererOffice, .woodWorker, .chickenCoop: return .wood
        case .stoneGathererOffice, .stoneMasonry: return .brick
        case .ironGathererOffice, .forge: return .iron
        default: return nil
        }
    }

    static func configureLighting(scene: SCNScene, snapshot: WorldSnapshot, style: VisualStyle) -> Double {
        let progress = min(1, max(0, snapshot.dayProgress))
        let hour = progress * 24
        let ramp = max(0, min(1, min((hour - 7) * 4, (19 - hour) * 4)))
        let sunlight = ramp * (0.55 + 0.45 * max(0, sin((hour - 7) * .pi / 12)))
        let overcast = snapshot.season.weather == .rain || snapshot.season.weather == .storm
        let sky = sunlight > 0 ? (overcast ? "#a5bac4" : (snapshot.season.weather == .heatwave ? "#f4d8ac" : "#d9edfb")) : "#1c2943"
        scene.background.contents = color(sky)
        let ambient = SCNLight(); ambient.type = .ambient
        ambient.color = color(sunlight > 0 ? "#fff3dc" : "#7184ad")
        ambient.intensity = 360 + 280 * sunlight
        let ambientNode = SCNNode(); ambientNode.light = ambient; scene.rootNode.addChildNode(ambientNode)
        let sun = SCNLight(); sun.type = .directional
        sun.color = color(overcast ? "#b4c5d3" : "#fff3d4")
        sun.intensity = sunlight * (overcast ? 420 : 850)
        sun.castsShadow = style == .realistic
        sun.shadowMode = .deferred; sun.shadowRadius = 4; sun.shadowSampleCount = 8
        let sunNode = SCNNode(); sunNode.light = sun
        sunNode.eulerAngles = SCNVector3(-Float.pi / 3, Float(progress * 2 * .pi), 0)
        scene.rootNode.addChildNode(sunNode)
        return sunlight
    }

    static func apply(style: VisualStyle, weather: Weather, to scene: SCNScene) {
        var nodes: [SCNNode] = []
        scene.rootNode.enumerateChildNodes { node, _ in nodes.append(node) }
        for node in nodes {
            if node.name == "castleEntranceTarget" { continue }
            guard let geometry = node.geometry else { continue }
            for material in geometry.materials {
                if var surface = material.diffuse.contents as? NSColor {
                    if style == .realistic {
                        surface = surface.blended(withFraction: 0.18, of: NSColor(white: 0.66, alpha: 1)) ?? surface
                    }
                    if weather == .heatwave {
                        surface = surface.blended(withFraction: 0.08, of: color("#efbc70")) ?? surface
                    } else if weather == .rain || weather == .storm {
                        surface = surface.blended(withFraction: 0.12, of: color("#8299a8")) ?? surface
                    }
                    material.diffuse.contents = surface
                }
                if style == .realistic { material.roughness.contents = node.name == "pond" ? 0.18 : 0.85 }
            }
            if style == .cartoon && node.name != "ground" && node.name != "pond" && node.name != "terrain" && node.name != "road" && node.name != "square" && node.name != "exteriorDoorPane" {
                let outlineGeometry = geometry.copy() as! SCNGeometry
                let material = SCNMaterial()
                material.diffuse.contents = NSColor.black
                material.lightingModel = .constant
                material.cullMode = .front
                outlineGeometry.materials = [material]
                let outline = SCNNode(geometry: outlineGeometry)
                outline.scale = SCNVector3(1.05, 1.05, 1.05)
                outline.renderingOrder = -1
                node.addChildNode(outline)
            }
        }
    }
    static func color(_ hex: String, fallback: NSColor = .gray) -> NSColor {
        let value = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard value.count == 6, let rgb = UInt32(value, radix: 16) else { return fallback }
        return NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                       green: CGFloat((rgb >> 8) & 255) / 255,
                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
    static func ground(_ season: SeasonView) -> NSColor {
        if season.hasSnowCover { return color("#e9f2f4") }
        switch season.season {
        case .autumn: return color("#b9be78")
        case .spring: return color("#d2edb0")
        default: return color("#c9e8a4")
        }
    }
    static func foliage(_ season: SeasonView, index: Int) -> NSColor {
        if season.season == .autumn {
            return ["#d18b42", "#c86242", "#dcb65b"][index % 3].withColor
        }
        return ["#68a955", "#79b85e", "#91c771"][index % 3].withColor
    }
}

private extension String {
    var withColor: NSColor { Palette.color(self) }
}
