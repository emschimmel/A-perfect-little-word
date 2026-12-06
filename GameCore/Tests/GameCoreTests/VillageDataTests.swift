//
//  VillageDataTests.swift
//  GameCoreTests
//
//  Tests for the village data structures
//

import XCTest
@testable import GameCore

final class VillageDataTests: XCTestCase {
    
    func testMockVillageCreation() {
        let mockVillage = MockVillageData.createMockVillage()
        
        // Test basic structure
        XCTAssertEqual(mockVillage.name, "Ons Dorp")
        XCTAssertEqual(mockVillage.day, 1)
        XCTAssertEqual(mockVillage.queen.name, "Koningin")
        XCTAssertEqual(mockVillage.queen.currency, 50)
        
        // Test people count
        XCTAssertEqual(mockVillage.people.count, 4)
        
        // Test houses count
        XCTAssertEqual(mockVillage.houses.count, 2)
        
        // Test building count
        XCTAssertEqual(mockVillage.buildings.count, 5)
        
        // Test farms count
        XCTAssertEqual(mockVillage.farms.count, 2)
        
        // Test chicken coop count
        XCTAssertEqual(mockVillage.chickenCoops.count, 1)
        
        // Test specific person
        let tom = mockVillage.getPerson(id: 1)
        XCTAssertNotNil(tom)
        XCTAssertEqual(tom?.name, "Tom")
        XCTAssertEqual(tom?.gender, .male)
        XCTAssertEqual(tom?.isChild, false)
        XCTAssertEqual(tom?.homeId, 1)
        
        // Test specific house
        let houseEik = mockVillage.getHouse(id: 1)
        XCTAssertNotNil(houseEik)
        XCTAssertEqual(houseEik?.name, "Huis Eik")
        XCTAssertEqual(houseEik?.level, 1)
        XCTAssertEqual(houseEik?.residents.count, 2)
        XCTAssertEqual(houseEik?.currency, 120)
        XCTAssertEqual(houseEik?.resources[.wood], 20)
        
        // Test specific building
        let woodOffice = mockVillage.getBuilding(id: 101)
        XCTAssertNotNil(woodOffice)
        XCTAssertEqual(woodOffice?.buildingType, .woodOffice)
        XCTAssertEqual(woodOffice?.workers.count, 1)
        XCTAssertEqual(woodOffice?.status, .active)
    }
    
    func testSimpleMockVillageCreation() {
        let simpleVillage = MockVillageData.createSimpleMockVillage()
        
        // Test basic structure
        XCTAssertEqual(simpleVillage.name, "Test Dorp")
        XCTAssertEqual(simpleVillage.day, 1)
        XCTAssertEqual(simpleVillage.queen.name, "Koningin")
        XCTAssertEqual(simpleVillage.queen.currency, 0)
        
        // Test people count
        XCTAssertEqual(simpleVillage.people.count, 4)
        
        // Test houses count
        XCTAssertEqual(simpleVillage.houses.count, 2)
        
        // Test buildings count
        XCTAssertEqual(simpleVillage.buildings.count, 3)
    }
    
    func testVillageSnapshotConvenienceMethods() {
        let mockVillage = MockVillageData.createMockVillage()
        
        // Test convenience methods
        XCTAssertEqual(mockVillage.totalPeople, 4)
        XCTAssertEqual(mockVillage.childCount, 1)
        XCTAssertEqual(mockVillage.adultCount, 3)
    }
}