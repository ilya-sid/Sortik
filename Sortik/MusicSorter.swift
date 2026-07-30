@preconcurrency import AVFoundation
@preconcurrency import AudioToolbox
import Foundation

struct SortProgress: Sendable {
    let processed: Int
    let total: Int
    let fileName: String
}

struct SortResult: Sendable {
    let moved: Int
    let failed: Int
}

enum MusicSorter {
    private static let supportedExtensions: Set<String> = ["mp3", "wav", "flac", "alac", "m4a"]
    private static let imageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "gif", "webp", "heic", "heif", "tif", "tiff", "bmp"
    ]
    private static let outputDirectoryNames: Set<String> = ["Отсортировано", "Sorted"]

    static func sort(
        folder: URL,
        destination: URL,
        names: SortNames,
        progress: @escaping @Sendable (SortProgress) async -> Void
    ) async throws -> SortResult {
        let fileManager = FileManager.default
        let output = destination
        let files = try audioFiles(
            in: folder,
            excluding: output == folder ? nil : output,
            fileManager: fileManager
        )

        try fileManager.createDirectory(at: output, withIntermediateDirectories: true)
        await progress(SortProgress(processed: 0, total: files.count, fileName: ""))

        var moved = 0
        var failed = 0
        var albumFolderDestinations: [URL: URL] = [:]

        for (index, file) in files.enumerated() {
            try Task.checkCancellation()
            await progress(SortProgress(
                processed: index,
                total: files.count,
                fileName: file.lastPathComponent
            ))

            do {
                let tags = await metadata(for: file)
                let artist = safePathComponent(
                    firstArtist(from: tags.artist),
                    fallback: names.unknownArtist
                )
                let album = safePathComponent(tags.album, fallback: names.unknownAlbum)
                let firstLevel = tags.isCompilation ? names.compilations : artist
                let destinationDirectory = output
                    .appendingPathComponent(firstLevel, isDirectory: true)
                    .appendingPathComponent(album, isDirectory: true)

                let sourceDirectory = file.deletingLastPathComponent()
                if sourceDirectory.lastPathComponent.localizedCaseInsensitiveCompare(album) == .orderedSame {
                    albumFolderDestinations[sourceDirectory] = destinationDirectory
                }

                try fileManager.createDirectory(
                    at: destinationDirectory,
                    withIntermediateDirectories: true
                )
                let destination = availableDestination(
                    for: file,
                    in: destinationDirectory,
                    fileManager: fileManager
                )
                if file.standardizedFileURL != destination.standardizedFileURL {
                    try fileManager.moveItem(at: file, to: destination)
                    moved += 1
                }
            } catch {
                failed += 1
            }

            await progress(SortProgress(
                processed: index + 1,
                total: files.count,
                fileName: file.lastPathComponent
            ))
        }

        for (sourceDirectory, destinationDirectory) in albumFolderDestinations {
            do {
                moved += try moveArtwork(
                    from: sourceDirectory,
                    to: destinationDirectory,
                    fileManager: fileManager
                )
            } catch {
                failed += 1
            }
        }

        for sourceDirectory in albumFolderDestinations.keys.sorted(by: {
            $0.pathComponents.count > $1.pathComponents.count
        }) {
            guard fileManager.fileExists(atPath: sourceDirectory.path),
                  try directoryContainsNoFiles(sourceDirectory, fileManager: fileManager) else {
                continue
            }
            do {
                try fileManager.trashItem(at: sourceDirectory, resultingItemURL: nil)
            } catch {
                // A failure to clean up must not undo successfully moved tracks.
            }
        }

        removeEmptyDirectories(in: folder, excluding: output, fileManager: fileManager)
        return SortResult(moved: moved, failed: failed)
    }

    private static func audioFiles(
        in folder: URL,
        excluding destination: URL?,
        fileManager: FileManager
    ) throws -> [URL] {
        guard let enumerator = fileManager.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            throw CocoaError(.fileReadUnknown)
        }

        var files: [URL] = []
        for case let url as URL in enumerator {
            if let destination,
               url.standardizedFileURL == destination.standardizedFileURL {
                enumerator.skipDescendants()
                continue
            }
            if outputDirectoryNames.contains(url.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }
            guard supportedExtensions.contains(url.pathExtension.lowercased()) else {
                continue
            }
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
            if values?.isRegularFile == true {
                files.append(url)
            }
        }
        return files.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
    }

    private static func metadata(
        for url: URL
    ) async -> (artist: String?, album: String?, isCompilation: Bool) {
        let asset = AVURLAsset(url: url)
        let commonItems = (try? await asset.load(.commonMetadata)) ?? []

        var artist: String?
        var album: String?
        for item in commonItems {
            if item.commonKey == .commonKeyArtist, artist == nil {
                artist = try? await item.load(.stringValue)
            } else if item.commonKey == .commonKeyAlbumName, album == nil {
                album = try? await item.load(.stringValue)
            }
        }

        var isCompilation = false
        if let formats = try? await asset.load(.availableMetadataFormats) {
            for format in formats {
                guard let items = try? await asset.loadMetadata(for: format) else { continue }
                for item in items {
                    let field = metadataFieldDescription(item)

                    if artist == nil, isArtistField(field),
                       let value = await metadataString(item), !value.isEmpty {
                        artist = value
                    }
                    if album == nil, isAlbumField(field),
                       let value = await metadataString(item), !value.isEmpty {
                        album = value
                    }
                    if isCompilationField(field), await metadataFlagIsTrue(item) {
                        isCompilation = true
                    }
                }
            }
        }

        if artist == nil || album == nil {
            let audioFileTags = audioToolboxMetadata(for: url)
            artist = artist ?? audioFileTags.artist
            album = album ?? audioFileTags.album
        }
        return (artist, album, isCompilation)
    }

    private static func audioToolboxMetadata(
        for url: URL
    ) -> (artist: String?, album: String?) {
        var audioFile: AudioFileID?
        guard AudioFileOpenURL(
            url as CFURL,
            .readPermission,
            0,
            &audioFile
        ) == noErr, let audioFile else {
            return (nil, nil)
        }
        defer { AudioFileClose(audioFile) }

        var dictionary: Unmanaged<CFDictionary>?
        var size = UInt32(MemoryLayout<Unmanaged<CFDictionary>?>.size)
        guard AudioFileGetProperty(
            audioFile,
            kAudioFilePropertyInfoDictionary,
            &size,
            &dictionary
        ) == noErr, let dictionary else {
            return (nil, nil)
        }

        let values = dictionary.takeRetainedValue() as NSDictionary
        let artist = values[kAFInfoDictionary_Artist] as? String
        let album = values[kAFInfoDictionary_Album] as? String
        return (
            artist?.trimmingCharacters(in: .whitespacesAndNewlines),
            album?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private static func metadataFieldDescription(_ item: AVMetadataItem) -> String {
        [
            item.identifier?.rawValue ?? "",
            item.commonKey?.rawValue ?? "",
            String(describing: item.key)
        ]
        .joined(separator: " ")
        .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        .lowercased()
    }

    private static func isArtistField(_ field: String) -> Bool {
        if field.contains("albumartist") || field.contains("album artist") {
            return false
        }
        return field.contains("artist") ||
            field.contains("tpe1") ||
            field.contains("©art")
    }

    private static func isAlbumField(_ field: String) -> Bool {
        if field.contains("albumartist") || field.contains("album artist") {
            return false
        }
        return field.contains("album") ||
            field.contains("talb") ||
            field.contains("©alb")
    }

    private static func isCompilationField(_ field: String) -> Bool {
        field.contains("compilation") ||
            field.contains("tcmp") ||
            field.contains("cpil")
    }

    private static func metadataString(_ item: AVMetadataItem) async -> String? {
        if let value = try? await item.load(.stringValue) {
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let value = try? await item.load(.numberValue) {
            return value.stringValue
        }
        return nil
    }

    private static func metadataFlagIsTrue(_ item: AVMetadataItem) async -> Bool {
        if let number = try? await item.load(.numberValue) {
            return number.boolValue
        }
        if let value = try? await item.load(.stringValue) {
            return ["1", "true", "yes"].contains(value.lowercased())
        }
        return false
    }

    private static func safePathComponent(_ value: String?, fallback: String) -> String {
        guard var value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return fallback
        }

        let forbidden = CharacterSet(charactersIn: "/:")
            .union(.controlCharacters)
        value = value.components(separatedBy: forbidden).joined(separator: " ")
        value = value.replacingOccurrences(
            of: #"\s+"#,
            with: " ",
            options: .regularExpression
        ).trimmingCharacters(in: .whitespacesAndNewlines)

        if value == "." || value == ".." || value.isEmpty {
            return fallback
        }
        return String(value.prefix(180))
    }

    private static func firstArtist(from value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return nil
        }

        // Audio tag editors commonly serialize multiple artists into one string.
        // Keep only the first value, regardless of the separator they selected.
        let separatorPattern = #"(?i)\s*(?:;|,|/|&|\bfeat\.?\b|\bft\.?\b|\bfeaturing\b)\s*"#
        guard let separator = value.range(
            of: separatorPattern,
            options: .regularExpression
        ) else {
            return value
        }

        let first = value[..<separator.lowerBound]
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return first.isEmpty ? nil : first
    }

    private static func availableDestination(
        for source: URL,
        in directory: URL,
        fileManager: FileManager
    ) -> URL {
        let original = directory.appendingPathComponent(source.lastPathComponent)
        if source.standardizedFileURL == original.standardizedFileURL {
            return original
        }
        guard fileManager.fileExists(atPath: original.path) else { return original }

        let baseName = source.deletingPathExtension().lastPathComponent
        let pathExtension = source.pathExtension
        var counter = 2
        while true {
            let name = "\(baseName) (\(counter)).\(pathExtension)"
            let candidate = directory.appendingPathComponent(name)
            if !fileManager.fileExists(atPath: candidate.path) {
                return candidate
            }
            counter += 1
        }
    }

    private static func moveArtwork(
        from sourceDirectory: URL,
        to destinationDirectory: URL,
        fileManager: FileManager
    ) throws -> Int {
        guard sourceDirectory.standardizedFileURL != destinationDirectory.standardizedFileURL else {
            return 0
        }
        guard fileManager.fileExists(atPath: sourceDirectory.path) else { return 0 }
        let contents = try fileManager.contentsOfDirectory(
            at: sourceDirectory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        var moved = 0
        for file in contents {
            let values = try? file.resourceValues(forKeys: [.isRegularFileKey])
            guard values?.isRegularFile == true,
                  imageExtensions.contains(file.pathExtension.lowercased()) else {
                continue
            }
            try fileManager.createDirectory(
                at: destinationDirectory,
                withIntermediateDirectories: true
            )
            let destination = availableDestination(
                for: file,
                in: destinationDirectory,
                fileManager: fileManager
            )
            try fileManager.moveItem(at: file, to: destination)
            moved += 1
        }
        return moved
    }

    private static func directoryContainsNoFiles(
        _ directory: URL,
        fileManager: FileManager
    ) throws -> Bool {
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return true
        }
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
            if values?.isRegularFile == true {
                return false
            }
        }
        return true
    }

    private static func removeEmptyDirectories(
        in root: URL,
        excluding output: URL,
        fileManager: FileManager
    ) {
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return
        }

        var directories: [URL] = []
        for case let url as URL in enumerator {
            if url == output || outputDirectoryNames.contains(url.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
            if values?.isDirectory == true {
                directories.append(url)
            }
        }

        for directory in directories.sorted(by: {
            $0.pathComponents.count > $1.pathComponents.count
        }) {
            guard let contents = try? fileManager.contentsOfDirectory(atPath: directory.path),
                  contents.isEmpty else {
                continue
            }
            try? fileManager.removeItem(at: directory)
        }
    }
}
