import AppKit
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case russian
    case english

    var id: String { rawValue }
    var displayName: String { self == .russian ? "Русский" : "English" }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case automatic
    case light
    case dark

    var id: String { rawValue }
}

@MainActor
final class AppSettings: ObservableObject {
    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    @Published var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }
    @Published var destinationPath: String? {
        didSet { UserDefaults.standard.set(destinationPath, forKey: "destinationPath") }
    }

    init() {
        language = AppLanguage(
            rawValue: UserDefaults.standard.string(forKey: "language") ?? ""
        ) ?? .russian
        theme = AppTheme(
            rawValue: UserDefaults.standard.string(forKey: "theme") ?? ""
        ) ?? .automatic
        destinationPath = UserDefaults.standard.string(forKey: "destinationPath")
    }

    var colorScheme: ColorScheme? {
        switch theme {
        case .automatic: nil
        case .light: .light
        case .dark: .dark
        }
    }

    func text(_ key: TextKey) -> String {
        language == .russian ? key.ru : key.en
    }

    var destinationFolder: URL? {
        destinationPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    func chooseDestinationFolder() {
        let panel = NSOpenPanel()
        panel.title = text(.chooseDestinationTitle)
        panel.prompt = text(.choose)
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        if panel.runModal() == .OK {
            destinationPath = panel.url?.path
        }
    }

    func useSourceFolderAsDestination() {
        destinationPath = nil
    }
}

enum TextKey {
    case settings, appearance, theme, automatic, light, dark, language
    case noFolder, chooseAudioFolder, choose, chooseFolderTitle
    case destination, sourceFolder, chooseDestination, chooseDestinationTitle
    case whatWillHappen, operationDescription, structure, safetyDescription
    case searching, sorting, of, completed, moved, errors, failedDescription
    case openOutput, stop, start, errorTitle, close

    var ru: String {
        switch self {
        case .settings: "Настройки"
        case .appearance: "Оформление"
        case .theme: "Тема"
        case .automatic: "Автоматически"
        case .light: "Светлая"
        case .dark: "Тёмная"
        case .language: "Язык интерфейса"
        case .destination: "Папка назначения"
        case .sourceFolder: "Та же папка"
        case .chooseDestination: "Выбрать другую…"
        case .chooseDestinationTitle: "Выберите папку назначения"
        case .noFolder: "Папка не выбрана"
        case .chooseAudioFolder: "Выберите папку с аудиофайлами"
        case .choose: "Выбрать"
        case .chooseFolderTitle: "Выберите папку с аудиофайлами"
        case .whatWillHappen: "Что произойдёт"
        case .operationDescription: "Аудиофайлы будут распределены по исполнителям и альбомам прямо в выбранной папке. Папку назначения можно изменить в настройках."
        case .structure: "Исполнитель / Альбом / Трек"
        case .safetyDescription: "Поддерживаются MP3, WAV, FLAC и ALAC. Сборники помещаются отдельно. Файлы без тегов получают категорию «Неизвестный», существующие файлы не перезаписываются."
        case .searching: "Поиск аудиофайлов…"
        case .sorting: "Сортировка…"
        case .of: "из"
        case .completed: "Сортировка завершена"
        case .moved: "Перемещено"
        case .errors: "Ошибок"
        case .failedDescription: "Некоторые файлы не удалось переместить. Они остались на прежнем месте."
        case .openOutput: "Открыть папку назначения"
        case .stop: "Остановить"
        case .start: "Начать сортировку"
        case .errorTitle: "Не удалось завершить сортировку"
        case .close: "Закрыть"
        }
    }

    var en: String {
        switch self {
        case .settings: "Settings"
        case .appearance: "Appearance"
        case .theme: "Theme"
        case .automatic: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        case .language: "Interface language"
        case .destination: "Destination folder"
        case .sourceFolder: "Same folder"
        case .chooseDestination: "Choose another…"
        case .chooseDestinationTitle: "Choose a destination folder"
        case .noFolder: "No folder selected"
        case .chooseAudioFolder: "Choose a folder containing audio files"
        case .choose: "Choose"
        case .chooseFolderTitle: "Choose a folder containing audio files"
        case .whatWillHappen: "What will happen"
        case .operationDescription: "Audio files will be organized into artist and album folders directly inside the selected folder. You can choose another destination in Settings."
        case .structure: "Artist / Album / Track"
        case .safetyDescription: "MP3, WAV, FLAC and ALAC are supported. Compilations are kept separately. Files without tags use an “Unknown” category, and existing files are never overwritten."
        case .searching: "Searching for audio files…"
        case .sorting: "Sorting…"
        case .of: "of"
        case .completed: "Sorting complete"
        case .moved: "Moved"
        case .errors: "Errors"
        case .failedDescription: "Some files could not be moved and remain in their original location."
        case .openOutput: "Open destination folder"
        case .stop: "Stop"
        case .start: "Start sorting"
        case .errorTitle: "Could not complete sorting"
        case .close: "Close"
        }
    }
}

struct SortNames: Sendable {
    let output: String
    let compilations: String
    let unknownArtist: String
    let unknownAlbum: String

    static func forLanguage(_ language: AppLanguage) -> SortNames {
        if language == .russian {
            SortNames(
                output: "Отсортировано",
                compilations: "Сборники",
                unknownArtist: "Неизвестный исполнитель",
                unknownAlbum: "Неизвестный альбом"
            )
        } else {
            SortNames(
                output: "Sorted",
                compilations: "Compilation",
                unknownArtist: "Unknown Artist",
                unknownAlbum: "Unknown Album"
            )
        }
    }
}
