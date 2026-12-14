import SwiftUI

/// Pushed destinations (DESIGN §3). The game is not a route: it is a full-screen cover (D-27).
enum Route: Hashable {
    case lands
    case levels(LandID)
    case album
    case settings
    case about
    case document(LegalDocument)
}

/// A level to play, presented as a full-screen cover over Level selection.
struct GameLaunch: Identifiable, Hashable {
    let land: LandID
    let level: Int
    var id: String { "\(land.rawValue)-\(level)" }
}

/// Navigation root (DESIGN §3).
struct RootView: View {
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(onPlay: { path.append(.lands) },
                     onAlbum: { path.append(.album) },
                     onSettings: { path.append(.settings) })
                .background(SwipeBackEnabler().frame(width: 0, height: 0))
                .navigationDestination(for: Route.self) { route in
                    destination(for: route)
                        .toolbar(.hidden, for: .navigationBar)
                }
        }
    }

    @ViewBuilder private func destination(for route: Route) -> some View {
        switch route {
        case .lands:
            LandSelectionView { land in path.append(.levels(land)) }
        case .levels(let id):
            if let land = Catalog.land(id) {
                LevelPathView(land: land) { exit in
                    switch exit {
                    case .album: path.append(.album)
                    case .otherLands: path = [.lands]
                    case .levels: break
                    }
                }
            }
        case .album:
            AlbumView { path = [.lands] }
        case .settings:
            SettingsView(onAbout: { path.append(.about) },
                         onResetDone: { path = [] })
        case .about:
            AboutView { document in path.append(.document(document)) }
        case .document(let document):
            DocumentView(document: document)
        }
    }
}

#Preview {
    RootView()
        .environment(AppModel(store: ProgressStore(directory: URL.temporaryDirectory.appending(path: "preview"))))
}
