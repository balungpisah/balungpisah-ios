import Foundation
import SwiftUI
import OSLog

let logger: Logger = Logger(subsystem: "com.balungpisah.BalungPisah", category: "BalungPisah")

@main
struct BalungPisahApp: App {

    @State private var authState = AuthState()

    init() {
        BalungPisahAppDelegate.shared.onInit()
    }

    var body: some Scene {
        WindowGroup {
            BalungPisahRootView()
                .environment(authState)
                .onAppear {
                    BalungPisahAppDelegate.shared.onLaunch()
                }
        }
    }
}

public struct BalungPisahRootView : View {
    @State var authState = AuthState()
    public init() {
    }

    public var body: some View {
        ContentView()
            .environment(authState)
            .task {
                logger.info("logs are viewable in the Xcode console")
            }
    }
}

public final class BalungPisahAppDelegate : Sendable {
    public static let shared = BalungPisahAppDelegate()

    private init() {
    }

    public func onInit() {
        logger.debug("onInit")
    }

    public func onLaunch() {
        logger.debug("onLaunch")
    }

    public func onResume() {
        logger.debug("onResume")
    }

    public func onPause() {
        logger.debug("onPause")
    }

    public func onStop() {
        logger.debug("onStop")
    }

    public func onDestroy() {
        logger.debug("onDestroy")
    }

    public func onLowMemory() {
        logger.debug("onLowMemory")
    }
}
