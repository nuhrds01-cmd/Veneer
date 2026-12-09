import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var library: AppLibraryViewModel

    var body: some View {
        NavigationSplitView {
            AppListSidebar()
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)
        } detail: {
            Group {
                if let app = library.selectedApp {
                    AppDetailView(app: app)
                } else {
                    ContentUnavailableView(
                        "Pick an app to refinish",
                        systemImage: "paintbrush.pointed",
                        description: Text("Choose an installed app to browse Veneer replacements.")
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.contentBackground)
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    library.refreshApps()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(library.isScanning)
                .help("Rescan Applications folders")

                Button {
                    library.showImporter = true
                } label: {
                    Label("Import", systemImage: "plus")
                }
                .disabled(library.selectedApp == nil)
                .help("Import an icon file for the selected app")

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
                library.presentError(error.localizedDescription)
            }
        }
        .overlay(alignment: .bottom) {
            if library.isApplying {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Applying icon…")
                        .font(.callout)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .macPanel(cornerRadius: 12)
                .padding(.bottom, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.25), value: library.isApplying)
        .alert(
            "Something went wrong",
            isPresented: $library.showErrorAlert
        ) {
            Button("Open Full Disk Access") {
                IconApplier.openFullDiskAccessSettings()
                library.dismissError()
            }
            Button("OK", role: .cancel) {
                library.dismissError()
            }
        } message: {
            Text(library.errorMessage ?? "")
        }
        .task {
            library.startIfNeeded()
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
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)

            List(selection: $library.selectedAppID) {
                ForEach(library.filteredApps) { app in
                    AppRowView(app: app)
                        .tag(app.id)
                        .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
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
            .scrollContentBackground(.hidden)
            .searchable(text: $library.searchText, placement: .sidebar, prompt: "Search apps")
        }
        .navigationTitle("Veneer")
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 8) {
                if library.isScanning {
                    ProgressView()
                        .controlSize(.mini)
                    Text("Scanning…")
                } else {
                    Text("\(library.filteredApps.count) apps")
                }
                Spacer(minLength: 0)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
        .onChange(of: library.selectedAppID) { _, newValue in
            library.selectAppID(newValue)
        }
    }
}
