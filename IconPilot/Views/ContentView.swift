import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var library: AppLibraryViewModel

    var body: some View {
        NavigationSplitView {
            AppListSidebar()
                .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 360)
        } detail: {
            if let app = library.selectedApp {
                AppDetailView(app: app)
            } else {
                ContentUnavailableView(
                    "Select an App",
                    systemImage: "square.grid.2x2",
                    description: Text("Pick an installed app to browse replacement icons.")
                )
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    library.refreshApps()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(library.isScanning)

                Button {
                    library.showImporter = true
                } label: {
                    Label("Import Icon", systemImage: "plus")
                }
                .disabled(library.selectedApp == nil)

                Button {
                    library.reapplyAllCustomizations()
                } label: {
                    Label("Re-apply All", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(library.store.items.isEmpty || library.isApplying)
                .help("Re-apply saved custom icons after app updates")
            }
        }
        .fileImporter(
            isPresented: $library.showImporter,
            allowedContentTypes: [.icns, .png, .jpeg],
            allowsMultipleSelection: false
        ) { result in
            guard let app = library.selectedApp else { return }
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    library.applyImportedIcon(fileURL: url, to: app)
                }
            case .failure(let error):
                library.errorMessage = error.localizedDescription
            }
        }
        .overlay(alignment: .bottom) {
            if library.isApplying {
                ProgressView("Applying icon…")
                    .padding(10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .padding()
            }
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { library.errorMessage != nil },
            set: { if !$0 { library.errorMessage = nil } }
        )) {
            Button("Open Full Disk Access") {
                IconApplier.openFullDiskAccessSettings()
                library.errorMessage = nil
            }
            Button("OK", role: .cancel) { library.errorMessage = nil }
        } message: {
            Text(library.errorMessage ?? "")
        }
    }
}

struct AppListSidebar: View {
    @EnvironmentObject private var library: AppLibraryViewModel

    var body: some View {
        VStack(spacing: 0) {
            Picker("Filter", selection: $library.filter) {
                ForEach(AppListFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            List(selection: $library.selectedAppID) {
                ForEach(library.filteredApps) { app in
                    AppRowView(app: app)
                        .tag(app.id)
                        .contextMenu {
                            Button(app.isHidden ? "Unhide" : "Hide") {
                                library.toggleHidden(for: app)
                            }
                            if app.isCustomized {
                                Button("Restore Original Icon", role: .destructive) {
                                    library.restoreOriginal(for: app)
                                }
                            }
                        }
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $library.searchText, prompt: "Search apps")
        }
        .navigationTitle("IconPilot")
        .safeAreaInset(edge: .bottom) {
            HStack {
                if library.isScanning {
                    ProgressView()
                        .controlSize(.small)
                    Text("Scanning…")
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(library.filteredApps.count) apps")
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .font(.caption)
            .padding(10)
            .background(.bar)
        }
        .onChange(of: library.selectedAppID) { _, newValue in
            // Defer so List selection finishes its view update before we publish.
            Task { @MainActor in
                guard let newValue,
                      let app = library.apps.first(where: { $0.id == newValue }) else { return }
                library.loadIcons(for: app)
            }
        }
    }
}
