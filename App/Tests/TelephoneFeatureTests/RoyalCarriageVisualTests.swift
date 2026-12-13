import SceneKit
import Testing
@testable import APerfectLittleWorld

struct RoyalCarriageVisualTests {
    @Test
    func carriageHasTwoHorsesFourWheelsAndASeatedGuard() throws {
        let carriage = RoyalCarriageVisual.make()
        #expect(carriage.name == "royalCarriage")
        #expect(carriage.childNodes.filter { $0.name == "carriageWheel" }.count == 4)
        #expect(carriage.childNodes.filter { $0.name == "carriageShaft" }.count == 2)
        #expect(carriage.childNodes.filter { $0.name == "carriageRein" }.count == 2)
        let horses = carriage.childNodes.filter { $0.name == "carriageHorse" }
        #expect(horses.count == 2)
        let left = try #require(horses.first { $0.position.x < 0 })
        let right = try #require(horses.first { $0.position.x > 0 })
        #expect(left.position.z == right.position.z)
        for horse in horses {
            #expect(horse.childNodes.filter { $0.name == "horseLeg" }.count == 4)
            #expect(horse.childNode(withName: "horseHarness", recursively: false) != nil)
        }
        let guardNode = try #require(carriage.childNode(withName: "carriageGuard", recursively: false))
        #expect(guardNode.childNode(withName: "guardLegs", recursively: false) != nil)
        #expect(carriage.childNode(withName: "driverSeat", recursively: false) != nil)
        #expect(carriage.childNode(withName: "carriageCabin", recursively: false) != nil)
    }
}
