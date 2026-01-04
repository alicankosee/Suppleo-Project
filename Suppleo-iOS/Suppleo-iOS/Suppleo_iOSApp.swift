//
//  Suppleo_iOSApp.swift
//  Suppleo-iOS
//
//  Created by Ali Can Köse on 1.10.2025.
//

import SwiftUI

@main
struct Suppleo_iOSApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
