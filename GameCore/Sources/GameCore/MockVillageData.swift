//
//  MockVillageData.swift
//  GameCore
//
//  This file provides mock data that matches the HTML mockup example.
//

import Foundation

// MARK: - Mock Data Generator

public struct MockVillageData {
    
    /// Creates a mock village snapshot that matches the HTML mockup data
    public static func createMockVillage() -> VillageSnapshot {
        var snapshot = VillageSnapshot(name: "Ons Dorp")
        
        // Create queen
        snapshot.queen.name = "Koningin"
        snapshot.queen.currency = 50
        
        // Create houses (using IDs from the mockup)
        let house1 = House(id: 1, name: "Huis Eik", level: 1, residents: [1, 2], currency: 120, resources: [.wood: 20, .stone: 5, .food: 8])
        let house2 = House(id: 2, name: "Huis Berk", level: 1, residents: [3, 4], currency: 90, resources: [.iron: 3, .wood: 10, .food: 6])
        
        snapshot.houses[1] = house1
        snapshot.houses[2] = house2
        
        // Create people (using IDs from the mockup)
        let person1 = Person(id: 1, name: "Tom", gender: .male, isChild: false, skills: [Skill(name: "Hout halen", level: 10), Skill(name: "Bouwen", level: 5), Skill(name: "Koken", level: 2), Skill(name: "Handelen", level: 1)], homeId: 1)
        let person2 = Person(id: 2, name: "Sara", gender: .female, isChild: false, skills: [Skill(name: "IJzer halen", level: 10), Skill(name: "Handelen", level: 3)], homeId: 1)
        let person3 = Person(id: 3, name: "Mo", gender: .male, isChild: false, skills: [Skill(name: "Jagen", level: 10), Skill(name: "Bouwen", level: 5)], homeId: 2)
        let person4 = Person(id: 4, name: "Lina", gender: .female, isChild: true, skills: [Skill(name: "Hout halen", level: 2)], homeId: 2)
        
        snapshot.people[1] = person1
        snapshot.people[2] = person2
        snapshot.people[3] = person3
        snapshot.people[4] = person4
        
        // Create buildings (using IDs from the mockup)
        let woodOffice = Building(id: 101, buildingType: .woodOffice, level: 1, workers: [1], status: .active, daysSinceLastActivity: 3)
        let huntOffice = Building(id: 102, buildingType: .huntOffice, level: 1, workers: [3], status: .active, daysSinceLastActivity: 3)
        let ironOffice = Building(id: 103, buildingType: .ironOffice, level: 1, workers: [], status: .idle, daysSinceLastActivity: 1)
        let stoneOffice = Building(id: 104, buildingType: .stoneOffice, level: 1, workers: [], status: .idle, daysSinceLastActivity: 2)
        let school = Building(id: 105, buildingType: .school, level: 1, workers: [2, 4], status: .active, daysSinceLastActivity: 3)
        
        snapshot.buildings[101] = woodOffice
        snapshot.buildings[102] = huntOffice
        snapshot.buildings[103] = ironOffice
        snapshot.buildings[104] = stoneOffice
        snapshot.buildings[105] = school
        
        // Create farms (using IDs from the mockup)
        let farm1 = Farm(id: 201, name: "Boerderij 1", farmType: .cows, built: true, produced: 12, stored: 8, careDays: 0)
        let farm2 = Farm(id: 202, name: "Boerderij 2", farmType: .grain, built: true, produced: 20, stored: 14, careDays: 1)
        
        snapshot.farms[201] = farm1
        snapshot.farms[202] = farm2
        
        // Create chicken coop (using ID from the mockup)
        let chickenCoop1 = ChickenCoop(
            id: 301,
            name: "Kippenhok 1",
            rooster: Chicken(name: "Haan Karel"),
            chickens: [Chicken(name: "Tok"), Chicken(name: "Piep"), Chicken(name: "Veer")],
            chicks: [Chicken(name: "Pluis", mother: "Tok")],
            eggsLaidToday: 1,
            eggsUncollected: 2,
            daysUncollected: 0,
            broodyDaysLeft: 0
        )
        
        snapshot.chickenCoops[301] = chickenCoop1
        
        // Add some events
        let event1 = Event(id: 1, day: 1, description: "Tom en Sara wonen in Huis Eik", eventType: .start)
        let event2 = Event(id: 2, day: 1, description: "Mo en Lina wonen in Huis Berk", eventType: .start)
        
        snapshot.events = [event1, event2]
        
        return snapshot
    }
    
    /// Creates a basic mock village for testing purposes
    public static func createSimpleMockVillage() -> VillageSnapshot {
        var snapshot = VillageSnapshot(name: "Test Dorp")
        
        // Create queen
        snapshot.queen.name = "Koningin"
        snapshot.queen.currency = 0
        
        // Create houses 
        let house1 = House(id: 1, name: "Huis Eik", level: 1, residents: [1, 2], currency: 100, resources: [.wood: 10, .food: 5])
        let house2 = House(id: 2, name: "Huis Berk", level: 1, residents: [3, 4], currency: 75, resources: [.stone: 5, .food: 6])
        
        snapshot.houses[1] = house1
        snapshot.houses[2] = house2
        
        // Create people 
        let person1 = Person(id: 1, name: "Tom", gender: .male, isChild: false, skills: [Skill(name: "Hout halen", level: 8)], homeId: 1)
        let person2 = Person(id: 2, name: "Sara", gender: .female, isChild: false, skills: [Skill(name: "IJzer halen", level: 7)], homeId: 1)
        let person3 = Person(id: 3, name: "Mo", gender: .male, isChild: false, skills: [Skill(name: "Jagen", level: 5)], homeId: 2)
        let person4 = Person(id: 4, name: "Lina", gender: .female, isChild: true, skills: [Skill(name: "Hout halen", level: 3)], homeId: 2)
        
        snapshot.people[1] = person1
        snapshot.people[2] = person2
        snapshot.people[3] = person3
        snapshot.people[4] = person4
        
        // Create some buildings
        let woodOffice = Building(id: 101, buildingType: .woodOffice, level: 1, workers: [1], status: .active)
        let huntOffice = Building(id: 102, buildingType: .huntOffice, level: 1, workers: [3], status: .active)
        let school = Building(id: 103, buildingType: .school, level: 1, workers: [2, 4], status: .active)
        
        snapshot.buildings[101] = woodOffice
        snapshot.buildings[102] = huntOffice
        snapshot.buildings[103] = school
        
        return snapshot
    }
}