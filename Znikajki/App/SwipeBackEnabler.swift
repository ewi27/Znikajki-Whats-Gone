import SwiftUI
import UIKit

/// Restores the system swipe-back gestures for the app's `NavigationStack` (DESIGN §3).
///
/// Hiding the navigation bar (needed for the custom 60 pt back button) disables UIKit's
/// interactive pop gestures. Verified in scaffold on iOS 18.3 and 26.3 (UI test
/// `testEdgeSwipeGoesBackOnPushedScreens`). This bridge re-enables them only for the navigation
/// controller it is placed in, and only while there is a screen to go back to. It covers the edge
/// swipe (all versions) and the iOS 26 content swipe. The game is a full-screen cover, outside the
/// stack, so these gestures never reach it (D-27).
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let navigationController else { return }
            navigationController.interactivePopGestureRecognizer?.delegate = self
            navigationController.interactivePopGestureRecognizer?.isEnabled = true
            if #available(iOS 26.0, *) {
                navigationController.interactiveContentPopGestureRecognizer?.delegate = self
                navigationController.interactiveContentPopGestureRecognizer?.isEnabled = true
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}
