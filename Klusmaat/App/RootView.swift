import SwiftUI

struct RootView: View {
    @Bindable private var state = AppState.shared

    var body: some View {
        TabView(selection: tabSelection) {
            tab(.search)
            tab(.overview)

            Tab(value: TabItem.post) {
                Color.clear
            } label: {
                tabLabel("Plaatsen", icon: "camera", isSelected: false)
            }

            tab(.replies)
            tab(.profile)
        }
        .background(KeyboardDismissOnTap())
        .tint(.brandGreen)
        .sheet(isPresented: $state.isShowingPost) {
            PostJobView { _ in
                state.show("Je klus is geplaatst", icon: "checkmark.circle.fill", destination: .posted)
            }
        }
    }

    private func tab(_ tab: AppTab) -> some TabContent<TabItem> {
        Tab(value: TabItem.app(tab)) {
            content(for: tab)
        } label: {
            tabLabel(tab.title, icon: tab.icon, isSelected: state.selectedTab == tab)
        }
    }

    private func tabLabel(_ title: String, icon name: String, isSelected: Bool) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(uiImage: icon(name, filled: isSelected))
                .environment(\.symbolVariants, .none)
        }
    }

    private func icon(_ name: String, filled: Bool) -> UIImage {
        let configuration = UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        if filled, let image = UIImage(systemName: name + ".fill", withConfiguration: configuration) {
            return image
        }
        return UIImage(systemName: name, withConfiguration: configuration) ?? UIImage()
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .search: HomeView()
        case .overview: OverviewView()
        case .replies: MessagesView()
        case .profile:
            if state.isSignedIn {
                NavigationStack { ProfileView() }
            } else {
                AccountView()
            }
        }
    }

    private var tabSelection: Binding<TabItem> {
        Binding {
            .app(state.selectedTab)
        } set: { item in
            switch item {
            case .app(let tab): state.selectedTab = tab
            case .post: post()
            }
        }
    }

    private func post() {
        if state.isSignedIn {
            state.isShowingPost = true
        } else {
            state.selectedTab = .profile
            state.show("Log in om een klus te plaatsen", icon: "person.crop.circle", style: .info)
        }
    }
}

private enum TabItem: Hashable {
    case app(AppTab)
    case post
}

#Preview {
    RootView()
}
