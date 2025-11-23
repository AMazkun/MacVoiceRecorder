//
//  PersistenceController.swift
//  VoiceRecMac
//
//  Created by admin on 22.11.2025.
//
import CoreData

import Foundation
// MARK: - Core Data Models
@objc(Recording)
public class Recording: NSManagedObject, Identifiable {
    @NSManaged public var id: UUID
    @NSManaged public var timestamp: Date
    @NSManaged public var duration: Double
    @NSManaged public var fileSize: Int64
    @NSManaged public var filePath: String
    @NSManaged public var format: String
}

extension Recording {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Recording> {
        return NSFetchRequest<Recording>(entityName: "Recording")
    }
}
