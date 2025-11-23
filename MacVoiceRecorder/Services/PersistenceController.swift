//
//  PersistenceController.swift
//  VoiceRecMac
//
//  Created by admin on 22.11.2025.
//
import CoreData

// MARK: - Persistence Controller
class PersistenceController {
    static let shared = PersistenceController()
    
    let container: NSPersistentContainer
    
    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "AudioRecorder")
        
        let description = container.persistentStoreDescriptions.first!
        
        if inMemory {
            description.url = URL(fileURLWithPath: "/dev/null")
        } else {
            description.type = NSSQLiteStoreType
            description.url = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask)
                .first!
                .appendingPathComponent("AudioRecorder.sqlite")
        }
        
        container.loadPersistentStores { _, error in
            if let error = error {
                fatalError("Core Data load error: \(error)")
            }
        }
        
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
    
    func saveAsync() async {
        let context = container.viewContext
        guard context.hasChanges else { return }
        
        do {
            try await context.perform {
                try context.save()
            }
        } catch {
            print("Save error: \(error)")
        }
        
    }
}

