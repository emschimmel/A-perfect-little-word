//
//  BuildingNames.swift
//  GameCore
//
//  D-426: humorous, thematic generated building names per type and language.
//  Content only (no game rules); every name is at most 20 characters, no digits.
//

import Foundation

/// Language of generated building names (D-426); stored names never change afterwards.
public enum NameLanguage: String, Codable, Sendable, CaseIterable { case english, dutch }

enum BuildingNames {
    static func names(for type: BuildingType, language: NameLanguage) -> [String] {
        switch language {
        case .english: return english[type] ?? []
        case .dutch: return dutch[type] ?? []
        }
    }

    /// Used only when every plain name of a type is taken; digits are never added.
    static let prefixes: [NameLanguage: [String]] = [
        .english: ["Old", "New", "Big", "Wee", "Grand", "Royal", "Lucky", "Sleepy"],
        .dutch: ["Oude", "Nieuwe", "Grote", "Kleine", "Dolle", "Koninklijke", "Lui", "Gouden"],
    ]

    /// Picks a seeded name that is not in `used` (lowercased). Returns nil only if even
    /// the prefixed variants (at most `Balance.nameMaximumLength` characters) are exhausted.
    static func pick(type: BuildingType, language: NameLanguage, used: Set<String>,
                     rng: inout SplitMix64) -> String? {
        let base = names(for: type, language: language)
        var candidates = base.filter { !used.contains($0.lowercased()) }
        if candidates.isEmpty {
            for prefix in prefixes[language] ?? [] {
                for name in base {
                    let candidate = prefix + " " + name
                    if candidate.count <= Balance.nameMaximumLength && !used.contains(candidate.lowercased()) {
                        candidates.append(candidate)
                    }
                }
            }
        }
        guard !candidates.isEmpty else { return nil }
        return candidates[Int.random(in: candidates.indices, using: &rng)]
    }

    static let english: [BuildingType: [String]] = [
        .main: ["Castle Overthinking", "Fort Fancy Pants", "The Royal Nap Palace", "Palace of Paperwork",
                "Her Majesty's Couch", "Throne Zone", "The Big Bossy Hall", "Crown Town Central",
                "Queen's Snack Fort", "Castle Bling", "Royal Pillow Fort", "Tiara Towers"],
        .house: ["Odin's Cave", "Hobbit Hole Deluxe", "Snore Manor", "The Leaky Roof", "Cozy Cranny",
                 "Mud Hut Mansion", "Home Sweet Hovel", "The Crumb Palace", "Sock Drawer Inn",
                 "Slipper Lodge", "Dragon's Doorstep", "Blanket Burrow"],
        .school: ["Center of Stupidity", "Dunce Cap Academy", "Hall of Half Facts", "Slate Wipers School",
                  "Big Brain Barn", "Doodle Academy", "Nap Time College", "Wise Fools Hall",
                  "Chalk Dust Castle", "Little Knowitalls", "The Daydream Den", "Oops University"],
        .forge: ["Hammer Time Forge", "The Clang Gang", "Sparky's Smithy", "Hot Metal Mayhem",
                 "Anvil Antics", "The Iron Grumble", "Bonk and Clank", "Molten Moods",
                 "Ding Dong Forge", "Fire and Fumble", "Bellows Bros", "The Sizzling Sword"],
        .stoneMasonry: ["Rock Bottom Masonry", "The Brick Chat", "Chisel Chit-Chat", "Pebble Pals",
                        "Stone Cold Bricks", "Boulder Buddies", "Mortar Mischief", "Rubble Trouble",
                        "Gravel Gossip", "Granite Giggles", "Cobble Wobble", "Block Party Works"],
        .woodWorker: ["Sawdust Sneezes", "Timber Tantrum", "Knotty Business", "The Wooden Spoonery",
                      "Splinter Cell", "Oak Joke Workshop", "Log Jam Carpentry", "Chip Off Block",
                      "Plank You Very Much", "Nail Biters", "Lumber Lumber", "Beaver's Dream"],
        .farmPlants: ["Lettuce Turnip Farm", "Peas on Earth", "Beet It Fields", "Radish Rascals",
                      "Kale Yeah Acres", "The Mellow Marrow", "Spud Muffin Farm", "Green Thumb Gulch",
                      "Turnip the Beet", "Carrot Top Patch", "Leaf It To Us", "Cabbage Patch Pals"],
        .farmAnimals: ["Moo Moo Meadow", "Udder Chaos Farm", "Baa Baa Barn", "Hay There Ranch",
                       "Oink Inc", "The Grumpy Goat", "Cluck Norris Ranch", "Mud Puddle Zoo",
                       "Wool You Be Mine", "Horsing Around", "Snout and About", "Pasture Bedtime"],
        .chickenCoop: ["Cluckingham Palace", "Egg Factor", "The Hen House Party", "Peck Hotel",
                       "Fowl Play Coop", "Cock-a-Doodle Inn", "Eggcellent Lodge", "Chick Magnet",
                       "Feather Duster Inn", "Scrambled Manor", "Pecking Order Inn", "Henny Penny Place"],
        .woodGathererOffice: ["Tree Hugger HQ", "Branch Office", "Leaf Me Alone", "Axe Me Anything",
                              "Wood You Mind", "Bark Park Office", "Timber Tracker", "Twig Twist Bureau",
                              "Lumberjack Lounge", "Forest Gump Office", "Stump Speech Hall", "Sap Happy Office"],
        .ironGathererOffice: ["Iron Will Office", "Ore Score Bureau", "Rust in Peace", "Magnet Mania HQ",
                              "Ironic Office", "Nugget Hunters", "Metal Detector Inn", "Pick and Grumble",
                              "Clink Clank Office", "Ore-some Office", "Heavy Metal HQ", "Rusty Bucket List"],
        .stoneGathererOffice: ["Rock Solid Office", "Stone Age Bureau", "Pebble Patrol", "Roll Me a Boulder",
                               "Gneiss Office", "Rock Paper Quarry", "Stone Cold Office", "Shale We Dance",
                               "Quarry Merry Office", "Boulder Dash HQ", "Cliffhanger Office", "Granite Taken"],
        .huntingOffice: ["Bow and Arrogant", "The Sneaky Stag", "Hide and Seek HQ", "Antler Anger Office",
                         "Deer Me Lodge", "Tracker Snackers", "Stalk Talk Office", "The Quiet Quiver",
                         "Boar Bore Lodge", "Arrow Marrow Hut", "Fur Real Hunters", "Camo Clowns HQ"],
        .market: ["Barter Starter", "Haggle Hall", "The Coin Carnival", "Bargain Bonanza",
                  "Penny Pincher Plaza", "Trade Parade", "The Greedy Goose", "Swap Shop Circus",
                  "Cash and Carry On", "Shopaholic Square", "Fiddle and Deal", "Hoard Board Market"],
        .restaurant: ["The Hungry Hobbit", "Belly Laugh Bistro", "Soup Oops Saloon", "Gobble Goblin Grill",
                      "The Tasty Tumble", "Munchy Manor", "Yum Yum Yurt", "The Saucy Spoon",
                      "Nibble Nook", "Grub Club", "The Stew Pew", "Snack Attack Shack"],
    ]

    static let dutch: [BuildingType: [String]] = [
        .main: ["Kasteel Kroonkluts", "Paleis Piekeren", "Burcht Bombarie", "Koninklijke Luierhal",
                "Troonzaal Pret", "Slot Zeurpiet", "Hof van Hoogmoed", "Het Grote Gezag",
                "Kroon en Kussen", "Paleis Poeha", "Gouden Gekkenhuis", "Burcht Bijzonder"],
        .house: ["Odins Hol", "Hoge Hoed Hut", "Sloffen Villa", "Het Lekke Dak", "Snurk Slot",
                 "Kussen Kasteeltje", "Huize Rommelkont", "Hobbit Hol", "Dekbed Domein",
                 "Krakende Krib", "Mijn Zolder", "Paddenstoelhuis"],
        .school: ["Centrum voor Domheid", "Dommen Academie", "Halve Waarheid Hal", "Krijtstof Kasteel",
                  "Slimme Sukkels", "Krabbel Academie", "Dutje Universiteit", "Huis van Verbazing",
                  "Grote Hoofden Hal", "Kladblok College", "Oeps Instituut", "Het Dagdroomhuis"],
        .forge: ["Hamertijd Smederij", "De Klingelbende", "Vonkje Smidse", "Heet IJzer Gedoe",
                 "Aambeeld Ambacht", "Gesmolten Gemoed", "Bonk en Klonk", "Blaasbalg Bende",
                 "Vuur en Vlam Smid", "Het Gloeiend Zwaard", "Smeer en Smeed", "Hoefijzer Hoek"],
        .stoneMasonry: ["Steenkoud Metsel", "Het Bakstenen Babbel", "Beitel Babbel", "Keitje Kameraden",
                        "Rotsvast Metselwerk", "Kei Gezellig", "Mortel Mopperen", "Gruis Gedoe",
                        "Graniet Gegiechel", "Kasseien Kuier", "Blokkendoos Werk", "Puin Poeha"],
        .woodWorker: ["Zaagsel Niesbui", "Planken Koorts", "Houtje Touwtje", "De Houten Lepel",
                      "Splinter Cel", "Eiken Grapjas", "Boomstam Bonanza", "Spaanders Hoek",
                      "Plank Gas Timmer", "Spijker Bijters", "Beverdroom", "Knoestige Zaken"],
        .farmPlants: ["Sla Mij Maar", "Erwtje Eerst", "Wortel Wereld", "Boontje Komt Om",
                      "Kool en Gezond", "Groene Vingers", "Aardappel Bonk", "Pastinaak Pret",
                      "Prei Prei Prei", "Bietenbende", "Radijs Rakkers", "Tuinbonen Tuin"],
        .farmAnimals: ["Boe Boe Weide", "Uier Chaos Hoeve", "Mee Mee Stal", "Hooi Hoi Hoeve",
                       "Knor Knor Stal", "De Norse Geit", "Kudde Kuier", "Modderpoel Zoo",
                       "Wol Je Mijn Schaap", "Paardenkoppen", "Snuit en Co", "Het Brave Varken"],
        .chickenCoop: ["Kippeneigenwijs", "Het Kakelpaleis", "Ei Ei Hotel", "Kakel Kasteel",
                       "Pikorde Pension", "Kukeleku Kroeg", "Eitje Erbij", "Veren Stofdoek",
                       "Roerei Residentie", "Henneke Penneke", "Kip Kip Hoera", "Het Eiergeheim"],
        .woodGathererOffice: ["Boomknuffel Bureau", "Takkenkantoor", "Blaadje Weg Kantoor", "Hout Zoekt Bureau",
                              "Bastkantoor", "Tak en Takel", "Stronk Stemming", "Eikel Kantoor",
                              "Hakhout Hoek", "Houtvester Hal", "Zaag Het Maar", "Boomverhaal Bureau"],
        .ironGathererOffice: ["IJzersterk Kantoor", "Erts Erger Bureau", "Roest in Vrede", "Magneet Manie",
                              "IJzeren Wil Kantoor", "Klont Jagers", "Metaal Detective", "Hak en Mopper",
                              "Kling Klang Kantoor", "Zwaar Metaal Hoek", "Roestige Emmer", "Ertsrijk Bureau"],
        .stoneGathererOffice: ["Rotsvast Kantoor", "Steentijd Bureau", "Keitje Patrouille", "Rol een Rotsblok",
                               "Steengoed Kantoor", "Kei Hard Kantoor", "Groeve Grappen", "Kiezel Kwartier",
                               "Rotsblok Rally", "Klip Klaar Hoek", "Steen des Aanstoots", "Gruis Genoeg Hal"],
        .huntingOffice: ["Boog en Bravoure", "De Sluwe Hert", "Verstoppertje Bureau", "Gewei Gedoe",
                         "Ree Gezellig Kantoor", "Sluipschutter Hut", "Wild Gokken Hoek", "De Stille Pijlkoker",
                         "Zwijn Zoeker Loge", "Pijl en Boog Pret", "Bont Kantoor", "Camouflage Clowns"],
        .market: ["Ruil Ruil Hal", "Pingel Plein", "Het Muntenfeest", "Koopjes Kermis",
                  "Duiten Dolhuis", "Handel Wandel", "De Gierige Gans", "Ruilwinkel Circus",
                  "Contant Kassa Kar", "Snuffel Plein", "Klets en Koop", "Schaarse Schatten"],
        .restaurant: ["De Hongerige Hobbit", "Bolle Buik Bistro", "Soep Slurp Salon", "Smikkel Smul Grill",
                      "De Smakelijke Tuimel", "Munch Paleis", "Jammie Jurt", "De Slodderlepel",
                      "Hap Hap Hoek", "Smul Club", "De Stoofpot Stoep", "Snack Aanval Shack"],
    ]
}
