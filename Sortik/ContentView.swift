import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var settings: AppSettings
    @StateObject private var model = SortViewModel()
    @State private var showsSettings = false

    var body: some View {
        ZStack {
            LiquidBackground()

            VStack(spacing: 22) {
                HStack {
                    Spacer()
                    Button {
                        showsSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .liquidGlassCircle()
                    .help(settings.text(.settings))
                    .disabled(model.isSorting)
                }

                folderCard
                if model.isSorting {
                    progressCard
                } else if let result = model.result {
                    resultCard(result)
                } else {
                    explanation
                }
                Spacer(minLength: 12)
                controls
            }
            .padding(26)
        }
        .alert(settings.text(.errorTitle), isPresented: $model.showsError) {
            Button(settings.text(.close), role: .cancel) {}
        } message: {
            Text(model.errorMessage)
        }
        .sheet(isPresented: $showsSettings) {
            SettingsView()
                .environmentObject(settings)
                .preferredColorScheme(settings.colorScheme)
        }
    }

    private var folderCard: some View {
        HStack(spacing: 14) {
            Image(systemName: model.selectedFolder == nil ? "folder.badge.plus" : "folder.fill")
                .font(.system(size: 25))
                .foregroundStyle(model.selectedFolder == nil ? Color.secondary : Color.blue)
                .frame(width: 38)
            VStack(alignment: .leading, spacing: 4) {
                Text(model.selectedFolder?.lastPathComponent ?? settings.text(.noFolder))
                    .font(.headline)
                    .lineLimit(1)
                Text(model.selectedFolder?.path ?? settings.text(.chooseAudioFolder))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Button(settings.text(.choose) + "…") {
                model.chooseFolder(
                    title: settings.text(.chooseFolderTitle),
                    prompt: settings.text(.choose)
                )
            }
            .disabled(model.isSorting)
        }
        .padding(18)
        .liquidGlass(cornerRadius: 20)
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label(settings.text(.whatWillHappen), systemImage: "info.circle")
                .font(.headline)
            Text(settings.text(.operationDescription))
                .foregroundStyle(.secondary)
            Text(settings.text(.structure))
                .font(.system(.body, design: .monospaced).weight(.medium))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            Text(settings.text(.safetyDescription))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlass(cornerRadius: 20)
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(model.processedCount == 0 ? settings.text(.searching) : settings.text(.sorting))
                    .font(.headline)
                Spacer()
                Text("\(model.processedCount) \(settings.text(.of)) \(model.totalCount)")
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: model.progress)
            if !model.currentFile.isEmpty {
                Text(model.currentFile)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(18)
        .liquidGlass(cornerRadius: 20, tint: .blue.opacity(0.12))
    }

    private func resultCard(_ result: SortResult) -> some View {
        VStack(spacing: 14) {
            Image(systemName: result.failed == 0 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 42))
                .foregroundStyle(result.failed == 0 ? .green : .orange)
            Text(settings.text(.completed))
                .font(.title3.weight(.semibold))
            HStack(spacing: 28) {
                ResultMetric(value: result.moved, label: settings.text(.moved))
                ResultMetric(value: result.failed, label: settings.text(.errors))
            }
            if result.failed > 0 {
                Text(settings.text(.failedDescription))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .liquidGlass(cornerRadius: 20)
    }

    private var controls: some View {
        HStack {
            if model.result != nil, let outputURL = model.outputFolder {
                Button(settings.text(.openOutput)) { NSWorkspace.shared.open(outputURL) }
            }
            Spacer()
            if model.isSorting {
                Button(settings.text(.stop), role: .cancel) { model.cancel() }
            } else {
                Button(settings.text(.start)) {
                    model.startSorting(
                        names: .forLanguage(settings.language),
                        destination: settings.destinationFolder
                    )
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(model.selectedFolder == nil)
            }
        }
    }
}

private struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text(settings.text(.settings))
                    .font(.title2.weight(.semibold))
                Spacer()
                Button(settings.text(.close)) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            Form {
                Picker(settings.text(.theme), selection: $settings.theme) {
                    Text(settings.text(.automatic)).tag(AppTheme.automatic)
                    Text(settings.text(.light)).tag(AppTheme.light)
                    Text(settings.text(.dark)).tag(AppTheme.dark)
                }
                .pickerStyle(.segmented)
                Picker(settings.text(.language), selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.displayName).tag(language)
                    }
                }
                .pickerStyle(.segmented)
                LabeledContent(settings.text(.destination)) {
                    VStack(alignment: .trailing, spacing: 6) {
                        Text(
                            settings.destinationFolder?.lastPathComponent
                                ?? settings.text(.sourceFolder)
                        )
                        .lineLimit(1)
                        .foregroundStyle(.secondary)
                        HStack {
                            if settings.destinationFolder != nil {
                                Button(settings.text(.sourceFolder)) {
                                    settings.useSourceFolderAsDestination()
                                }
                            }
                            Button(settings.text(.chooseDestination)) {
                                settings.chooseDestinationFolder()
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
        }
        .padding(24)
        .frame(width: 500, height: 320)
        .background {
            LiquidBackground()
        }
    }
}

private struct LiquidBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        (colorScheme == .dark ? Color.black : Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea()
    }
}

private extension View {
    @ViewBuilder
    func liquidGlass(cornerRadius: CGFloat, tint: Color = .clear) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(
                tint == .clear ? .regular : .regular.tint(tint),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(tint)
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 0.7)
                    .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(0.08), radius: 18, y: 8)
        }
    }

    @ViewBuilder
    func liquidGlassCircle() -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(.regular.interactive(), in: Circle())
        } else {
            background(.ultraThinMaterial, in: Circle())
                .overlay { Circle().stroke(.white.opacity(0.2), lineWidth: 0.7) }
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        }
    }
}

private struct ResultMetric: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: 3) {
            Text(value.formatted()).font(.title2.weight(.semibold))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}
