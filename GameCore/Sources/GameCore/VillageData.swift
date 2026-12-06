//
//  VillageData.swift
//  GameCore
//
//  This file defines the data structures used to represent village state in the simulation.
//

import Foundation

// MARK: - Basic Types

/// A unique identifier for entities in the game
public typealias ID = Int64

/// Represents a person in the village
public struct Person: Codable, Equatable {
    public let id: ID
    public var name: String
    public let gender: Gender
    public let isChild: Bool
    public var currentActivity: Activity?
    public var skills: [Skill]
    public var homeId: ID
    public var workplaceId: ID?
    
    public init(id: ID, name: String, gender: Gender, isChild: Bool, skills: [Skill] = [], homeId: ID) {
        self.id = id
        self.name = name
        self.gender = gender
        self.isChild = isChild
        self.skills = skills
        self.homeId = homeId
    }
}

/// Gender of a person
public enum Gender: String, Codable, CaseIterable {
    case male = "Jongen"
    case female = "Meisje"
}

/// Current activity of a person
public enum Activity: String, Codable {
    case gatheringWood = "Haalt hout"
    case gatheringIron = "Haalt ijzer"
    case gatheringStone = "Haalt steen"
    case hunting = "Jaagt op eten"
    case learning = "Leert"
    case working = "Werkt"
    case sleeping = "Slaapt"
    case playing = "Speelt"
}

/// Represents a skill a person can have
public struct Skill: Codable, Equatable {
    public let name: String
    public var level: Int
    
    public init(name: String, level: Int) {
        self.name = name
        self.level = level
    }
}

/// Represents a house in the village
public struct House: Codable, Equatable {
    public let id: ID
    public var name: String
    public var level: Int
    public var residents: [ID] // Array of person IDs
    public var currency: Int
    public var resources: [Resource: Int]
    
    public init(id: ID, name: String, level: Int = 1, residents: [ID] = [], currency: Int = 0, resources: [Resource: Int] = [:]) {
        self.id = id
        self.name = name
        self.level = level
        self.residents = residents
        self.currency = currency
        self.resources = resources
    }
}

/// Represents a building in the village
public struct Building: Codable, Equatable {
    public let id: ID
    public var buildingType: BuildingType
    public var level: Int
    public var workers: [ID] // Array of worker person IDs
    public var status: BuildingStatus
    public var daysSinceLastActivity: Int
    
    public init(id: ID, buildingType: BuildingType, level: Int = 1, workers: [ID] = [], status: BuildingStatus = .idle, daysSinceLastActivity: Int = 0) {
        self.id = id
        self.buildingType = buildingType
        self.level = level
        self.workers = workers
        self.status = status
        self.daysSinceLastActivity = daysSinceLastActivity
    }
}

/// Building types
public enum BuildingType: String, Codable, CaseIterable {
    case woodOffice = "Houtkantoor"
    case huntOffice = "Jachtkantoor"
    case ironOffice = "IJzerkantoor"
    case stoneOffice = "Steenkantoor"
    case school = "School"
    case market = "Markt"
    case mainBuilding = "Hoofdgebouw"
    case farm = "Boerderij"
    case chickenCoop = "Kippenhok"
}

/// Building status
public enum BuildingStatus: String, Codable {
    case idle = "Wacht op werker"
    case active = "Bezig"
}

/// Represents a resource in the game
public struct Resource: String, Codable, CaseIterable {
    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
    
    public let rawValue: String
    
    public static let wood = Resource("Hout")
    public static let iron = Resource("IJzer")
    public static let stone = Resource("Steen")
    public static let food = Resource("Eten")
}

/// Represents a farm in the village
public struct Farm: Codable, Equatable {
    public let id: ID
    public var name: String
    public var farmType: FarmType
    public var built: Bool
    public var produced: Int // Amount of product produced today
    public var stored: Int // Amount currently stored
    public var careDays: Int // Number of days not cared for
    
    public init(id: ID, name: String, farmType: FarmType, built: Bool = true, produced: Int = 0, stored: Int = 0, careDays: Int = 0) {
        self.id = id
        self.name = name
        self.farmType = farmType
        self.built = built
        self.produced = produced
        self.stored = stored
        self.careDays = careDays
    }
}

/// Farm types (also includes plant types)
public enum FarmType: String, Codable, CaseIterable {
    case cows = "koeien"
    case chickens = "kippen"
    case pigs = "varkens"
    case goats = "geiten"
    case sheep = "schapen"
    case grain = "graan"
    case potatoes = "aardappelen"
    case corn = "mais"
}

/// Represents a chicken coop in the village
public struct ChickenCoop: Codable, Equatable {
    public let id: ID
    public var name: String
    public var rooster: Chicken?
    public var chickens: [Chicken]
    public var chicks: [Chicken]
    public var eggsLaidToday: Int
    public var eggsUncollected: Int
    public var daysUncollected: Int
    public var broodyDaysLeft: Int
    
    public init(id: ID, name: String, rooster: Chicken? = nil, chickens: [Chicken] = [], chicks: [Chicken] = [], eggsLaidToday: Int = 0, eggsUncollected: Int = 0, daysUncollected: Int = 0, broodyDaysLeft: Int = 0) {
        self.id = id
        self.name = name
        self.rooster = rooster
        self.chickens = chickens
        self.chicks = chicks
        self.eggsLaidToday = eggsLaidToday
        self.eggsUncollected = eggsUncollected
        self.daysUncollected = daysUncollected
        self.broodyDaysLeft = broodyDaysLeft
    }
}

/// Represents a chicken in the coop (includes rooster)
public struct Chicken: Codable, Equatable {
    public var name: String
    public var mother: String? // For chicks
    
    public init(name: String, mother: String? = nil) {
        self.name = name
        self.mother = mother
    }
}

/// Represents the main village state (snapshot)
public struct VillageSnapshot: Codable {
    public var name: String
    public var day: Int
    public var timeOfDay: TimeOfDay
    public var queen: Queen
    public var people: [ID: Person]
    public var houses: [ID: House]
    public var buildings: [ID: Building]
    public var farms: [ID: Farm]
    public var chickenCoops: [ID: ChickenCoop]
    public var events: [Event]
    
    public init(name: String, day: Int = 1, timeOfDay: TimeOfDay = .midday) {
        self.name = name
        self.day = day
        self.timeOfDay = timeOfDay
        self.queen = Queen(id: 1, name: "Koningin")
        self.people = [:]
        self.houses = [:]
        self.buildings = [:]
        self.farms = [:]
        self.chickenCoops = [:]
        self.events = []
    }
}

/// Represents the queen
public struct Queen: Codable, Equatable {
    public let id: ID
    public var name: String
    public var currency: Int
    
    public init(id: ID, name: String, currency: Int = 0) {
        self.id = id
        self.name = name
        self.currency = currency
    }
}

/// Time of day in the simulation
public enum TimeOfDay: String, Codable, CaseIterable {
    case morning = "morning" // 07:00
    case schoolout = "schoolout" // 14:15
    case midday = "midday" // 14:30
    case evening = "evening" // 18:45
    case night = "night" // 22:00
}

/// Represents an event in the village
public struct Event: Codable, Equatable {
    public let id: ID
    public var day: Int
    public var description: String
    public var eventType: EventType
    
    public init(id: ID, day: Int, description: String, eventType: EventType) {
        self.id = id
        self.day = day
        self.description = description
        self.eventType = eventType
    }
}

/// Event types
public enum EventType: String, Codable {
    case work = "Werk"
    case learning = "Leren"
    case house = "Huis"
    case birth = "Geboorte"
    case start = "Start"
    case death = "Sterf"
}

// MARK: - Convenience Methods

extension VillageSnapshot {
    /// Returns the total number of people in the village
    public var totalPeople: Int {
        return people.count
    }
    
    /// Returns the number of children in the village
    public var childCount: Int {
        return people.values.filter { $0.isChild }.count
    }
    
    /// Returns the number of adults in the village
    public var adultCount: Int {
        return people.values.filter { !$0.isChild }.count
    }
    
    /// Gets a person by ID
    public func getPerson(id: ID) -> Person? {
        return people[id]
    }
    
    /// Gets a house by ID
    public func getHouse(id: ID) -> House? {
        return houses[id]
    }
    
    /// Gets a building by ID
    public func getBuilding(id: ID) -> Building? {
        return buildings[id]
    }
}