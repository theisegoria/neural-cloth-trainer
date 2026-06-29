import AppKit
import ClothTrainerKit
import EvoToolsCommon
import SwiftUI

@main
struct ClothTrainerStandaloneApp: App {
    @NSApplicationDelegateAdaptor(EvoToolsStandaloneAppDelegate.self) private var appDelegate

    var body: some Scene {
        makeStandaloneToolScene(
            title: "Neural Cloth Trainer",
            id: "cloth-trainer-native-v2",
            minWidth: 1320,
            minHeight: 780,
            defaultWidth: 1500,
            defaultHeight: 880
        ) {
            ClothTrainerKit.makeRootView()
        }
    }
}
