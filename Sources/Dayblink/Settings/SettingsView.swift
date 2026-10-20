import SwiftUI

struct SettingsView: View {
    let repository: any AgendaRepository

    var body: some View {
        TabView {
            AccountSection(repository: repository)
                .tabItem { Label("Account", systemImage: "person.crop.circle") }
            SourcesSection(repository: repository)
                .tabItem { Label("Calendars & Lists", systemImage: "list.bullet") }
            GeneralSection()
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 460, height: 320)
    }
}
