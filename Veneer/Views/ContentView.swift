import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var library: AppLibraryViewModel

    @State private var showHealth = false

    var body: some View {
        NavigationSplitView {
            AppListSidebar()
                .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 420)
        } detail: {
            Group {
                if library.selectedApps.count > 1 {
                    BatchDetailView(apps: library.selectedApps)
                } else if let app = library.selectedApp {
                    AppDetailView(app: app).id(app.id)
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
                Button { showHealth = true } label: {
                    Label("Icon Health", systemImage: "heart.text.square")
                }.help("Check saved icons")
                if library.pendingCount > 0 {
                    Button {
                        library.reapplyPendingCustomizations()
                    } label: {
                        Label("Apply Pending (\(library.pendingCount))", systemImage: "arrow.clockwise.circle.fill")
                    }
                    .disabled(library.isApplying)
                    .help("Restore saved icons cleared by app updates")
                }

                Button {
                    library.refinishDock()
                } label: {
                    Label(
                        library.dockAppsNeedingRefinish.isEmpty
                            ? "Dock"
                            : "Refinish Dock (\(library.dockAppsNeedingRefinish.count))",
                        systemImage: "dock.rectangle"
                    )
                }
                .disabled(library.isApplying)
                .help("Select Dock apps that still need a custom finish")

                Button {
                    library.undoLastChange()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(!library.canUndo || library.isApplying)
                .help(library.lastHistorySummary ?? "Undo last icon change")
                .keyboardShortcut("z", modifiers: [.command])

                Menu {
                    ForEach(AppSortMode.allCases) { mode in
                        Button {
                            library.sortMode = mode
                        } label: {
                            HStack {
                                Text(mode.title)
                                if library.sortMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label("Sort", systemImage: "arrow.up.arrow.down")
                }
                .help("Sort the app list")

                Menu {
                    Button("Save Current as Profile…") {
                        library.beginSaveProfile()
                    }
                    .disabled(library.store.items.isEmpty)

                    if !library.store.profiles.isEmpty {
                        Divider()
                        ForEach(library.store.profiles) { profile in
                            Button("Apply “\(profile.name)”") {
                                library.applyProfile(profile)
                            }
                        }
                    }
                } label: {
                    Label("Profiles", systemImage: "rectangle.stack")
                }
                .help("Save or switch Dock icon profiles")
                .id(library.storeRevision)

                Menu {
                    Button("Export Backup…") {
                        library.exportBackup()
                    }
                    .disabled(library.store.items.isEmpty && library.store.profiles.isEmpty)
                    Button("Import Backup…") {
                        library.showBackupImporter = true
                    }
                } label: {
                    Label("Backup", systemImage: "externaldrive")
                }
                .help("Export or import a Veneer backup zip")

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
                .disabled(library.selectedApp == nil || library.selectedApps.count > 1)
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
        .fileImporter(
            isPresented: $library.showBackupImporter,
            allowedContentTypes: [.zip],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    library.importBackup(from: url)
                }
            case .failure(let error):
                library.presentError(error.localizedDescription)
            }
        }
        .sheet(isPresented: $showHealth) { IconHealthView() }
        .sheet(isPresented: $library.showSaveProfileSheet) {
            SaveProfileSheet()
                .environmentObject(library)
        }
        .overlay(alignment: .bottom) {
            if library.isApplying {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text(library.statusMessage ?? "Applying icon…")
                        .font(.callout)
                        .lineLimit(1)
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
            HStack(spacing: 8) {
                Picker("Filter", selection: $library.filter) {
                    ForEach(AppListFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)

                Picker("Sort", selection: $library.sortMode) {
                    ForEach(AppSortMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)

            List(selection: $library.selectedAppIDs) {
                ForEach(library.filteredApps) { app in
                    AppRowView(app: app)
                        .tag(app.id)
                        .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                        .contextMenu {
                            Button(library.isFavorite(app) ? "Remove Favorite" : "Add Favorite") {
                                library.toggleFavorite(for: app)
                            }
                            Button(app.isHidden ? "Unhide" : "Hide") {
                                library.toggleHidden(for: app)
                            }
                            if library.isPending(app) {
                                Button("Re-apply Saved Icon") {
                                    library.reapplyCustomization(for: app)
                                }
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
                    if library.pendingCount > 0 {
                        Text("·")
                        Text("\(library.pendingCount) pending")
                            .foregroundStyle(Theme.accentBlue)
                    }
                    if !library.dockAppsNeedingRefinish.isEmpty {
                        Text("·")
                        Text("\(library.dockAppsNeedingRefinish.count) Dock bare")
                            .foregroundStyle(Theme.accentBlue)
                    }
                    if library.selectedAppIDs.count > 1 {
                        Text("·")
                        Text("\(library.selectedAppIDs.count) selected")
                    }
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
        .onChange(of: library.selectedAppIDs) { _, newValue in
            library.selectAppIDs(newValue)
        }
    }
}

struct BatchDetailView: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    let apps: [InstalledApp]

    private let columns = [
        GridItem(.adaptive(minimum: 118, maximum: 148), spacing: 14),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(apps.count) apps selected")
                        .font(.system(.largeTitle, design: .default, weight: .semibold))
                    Text(library.previewMode ? "Click a replacement to preview it for every selected app." : "Click a replacement to apply it to every selected app.")
                        .foregroundStyle(.secondary)
                    if let status = library.statusMessage {
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(apps) { app in
                                Image(nsImage: library.displayIcon(for: app, size: 48))
                                    .resizable()
                                    .frame(width: 48, height: 48)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .help(app.name)
                            }
                        }
                    }
                }

                Divider().opacity(0.35)

                if let seed = apps.first {
                    DockPreview(app: seed)
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Replacement icons")
                            .font(.title2.weight(.semibold))
                        if !library.hasAPIKey {
                            APIKeyCallout()
                        } else if library.isSearchingIcons {
                            HStack(spacing: 12) {
                                ProgressView()
                                Text("Searching macosicons.com…")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 160)
                        } else if library.remoteIcons.isEmpty {
                            Button("Search using \(seed.name)") {
                                library.loadIcons(for: seed, force: true)
                            }
                            .buttonStyle(.borderedProminent)
                        } else {
                            LazyVGrid(columns: columns, spacing: 16) {
                                ForEach(library.remoteIcons) { icon in
                                    RemoteIconCell(
                                        icon: icon,
                                        confidence: library.matchConfidence(for: icon, app: seed)
                                    ) {
                                        library.choose(icon, for: apps)
                                    }
                                    .disabled(library.isApplying)
                                }
                            }
                        }
                    }
                }
            }
            .padding(Theme.contentInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.contentBackground)
        .navigationTitle("Batch apply")

    }
}

struct SaveProfileSheet: View {
    @EnvironmentObject private var library: AppLibraryViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Save icon profile")
                .font(.title2.weight(.semibold))
            Text("Captures every current customization so you can switch finishes later.")
                .foregroundStyle(.secondary)
            TextField("Name (e.g. Work, Dark, Minimal)", text: $library.profileNameDraft)
                .textFieldStyle(.roundedBorder)
                .onSubmit { library.saveProfileFromDraft() }
            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Save") {
                    library.saveProfileFromDraft()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(library.profileNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}

private struct IconHealthView: View {
    @EnvironmentObject var library: AppLibraryViewModel
    @Environment(\.dismiss) var dismiss

    private enum Status: String, CaseIterable {
        case failed = "Re-apply failed"
        case pending = "Needs re-apply"
        case missing = "App missing"
        case applied = "Custom icon present"
    }

    var body: some View {
        let groups = Dictionary(grouping: library.store.items.values) { item -> Status in
            guard FileManager.default.fileExists(atPath: item.appPath) else { return .missing }
            if library.repairErrors[item.appPath] != nil { return .failed }
            return library.pendingAppPaths.contains(item.appPath) ? .pending : .applied
        }
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Icon Health").font(.title2.bold())
                Spacer()
                Button("Check Again") { library.checkHealth() }
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            Text("Checks whether Finder has a custom icon for each saved app.")
                .foregroundStyle(.secondary)
            if groups.isEmpty {
                ContentUnavailableView("No saved icons", systemImage: "square.grid.2x2")
            } else {
                List {
                    ForEach(Status.allCases, id: \.self) { status in
                        if let items = groups[status] {
                            Section("\(status.rawValue) · \(items.count)") {
                                ForEach(items.sorted { $0.appName < $1.appName }) { item in
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(item.appName).bold()
                                            Text(item.appPath).font(.caption).foregroundStyle(.secondary)
                                            if status == .failed {
                                                Text(library.repairErrors[item.appPath] ?? "").foregroundStyle(.red)
                                            }
                                        }
                                        Spacer()
                                        if status == .pending || status == .failed {
                                            Button("Re-apply") { library.retry(item) }
                                        } else if status == .missing {
                                            Text("Reinstall to restore").foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Button("Re-apply Pending (\(library.pendingCount))") {
                    library.reapplyPendingCustomizations()
                }.disabled(library.pendingCount == 0)
            }
        }
        .disabled(library.isApplying)
        .padding(22).frame(width: 580, height: 460)
        .onAppear { library.checkHealth() }
    }
}
