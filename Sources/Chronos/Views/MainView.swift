import SwiftUI;
import SwiftData;
import AppKit;

struct MainView: View {
    enum Section: String, CaseIterable, Identifiable {
        case timer = "Timer";
        case reports = "Reports";
        case entries = "Entries";
        case invoices = "Invoices";
        case clients = "Clients";
        case projects = "Projects";
        case settings = "Settings";
        
        var id: String { return rawValue; }
        
        var icon: String {
            switch self {
            case .timer: return "timer";
            case .reports: return "chart.bar.xaxis";
            case .entries: return "list.bullet.rectangle";
            case .invoices: return "doc.text";
            case .clients: return "person.2";
            case .projects: return "folder";
            case .settings: return "gearshape";
            }
        }
    }
    
    @Environment(AppState.self) private var appState;
    @Environment(\.openWindow) private var openWindow;
    @State private var selection: Section? = .timer;
    
    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(Section.allCases) { section in
                    Label(section.rawValue, systemImage: section.icon)
                        .tag(section);
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190);
        } detail: {
            switch selection ?? .timer {
            case .timer:
                TimerScreenView();
            case .reports:
                ReportsScreenView();
            case .entries:
                EntriesScreenView();
            case .invoices:
                InvoicesScreenView();
            case .clients:
                ClientsScreenView();
            case .projects:
                ProjectsScreenView();
            case .settings:
                SettingsScreenView();
            }
        }
        .frame(minWidth: 760, minHeight: 560)
        .onAppear {
            // Registered here so the menu bar extra can bring the window back after it
            // has been closed — the view that listens for the request is gone by then.
            appState.openMainWindowAction = {
                openWindow(id: SceneID.mainWindow);
                NSApp.activate(ignoringOtherApps: true);
            };
        }
        .onReceive(NotificationCenter.default.publisher(for: .chronosOpenMainWindow)) { _ in
            openWindow(id: SceneID.mainWindow);
            NSApp.activate(ignoringOtherApps: true);
        }
    }
}
