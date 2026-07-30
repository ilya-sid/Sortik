import AppKit
import Foundation

@MainActor
final class SortViewModel: ObservableObject {
    @Published var selectedFolder: URL?
    @Published var isSorting = false
    @Published var processedCount = 0
    @Published var totalCount = 0
    @Published var currentFile = ""
    @Published var result: SortResult?
    @Published var errorMessage = ""
    @Published var showsError = false

    private var sortingTask: Task<Void, Never>?

    @Published private(set) var outputFolder: URL?

    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(processedCount) / Double(totalCount)
    }

    func chooseFolder(title: String, prompt: String) {
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = prompt
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false

        if panel.runModal() == .OK {
            selectedFolder = panel.url
            result = nil
            processedCount = 0
            totalCount = 0
            currentFile = ""
            outputFolder = nil
        }
    }

    func startSorting(names: SortNames, destination: URL?) {
        guard let folder = selectedFolder else { return }
        let destinationFolder = destination ?? folder

        isSorting = true
        result = nil
        processedCount = 0
        totalCount = 0
        currentFile = ""
        outputFolder = destinationFolder

        sortingTask = Task {
            do {
                let result = try await MusicSorter.sort(
                    folder: folder,
                    destination: destinationFolder,
                    names: names
                ) { [weak self] update in
                    await MainActor.run {
                        self?.totalCount = update.total
                        self?.processedCount = update.processed
                        self?.currentFile = update.fileName
                    }
                }
                self.result = result
            } catch is CancellationError {
                // Cancellation is an expected user action.
            } catch {
                errorMessage = error.localizedDescription
                showsError = true
            }
            isSorting = false
            currentFile = ""
        }
    }

    func cancel() {
        sortingTask?.cancel()
    }
}
