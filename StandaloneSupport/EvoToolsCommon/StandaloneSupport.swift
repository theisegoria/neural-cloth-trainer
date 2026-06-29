import AppKit
import Foundation
import SwiftUI

public struct ToolMetadata: Hashable, Identifiable, Sendable {
    public let id: String
    public let displayName: String
    public let summary: String
    public let symbolName: String
    public let bundleIdentifier: String

    public init(
        id: String,
        displayName: String,
        summary: String,
        symbolName: String,
        bundleIdentifier: String
    ) {
        self.id = id
        self.displayName = displayName
        self.summary = summary
        self.symbolName = symbolName
        self.bundleIdentifier = bundleIdentifier
    }
}

public protocol ToolKit {
    associatedtype RootView: View
    static var metadata: ToolMetadata { get }
    @MainActor static func makeRootView() -> RootView
}

public enum ToolArtifactKind: String, CaseIterable, Codable, Hashable, Sendable {
    case unknown
    case directory
    case log
    case json
    case image
    case profile
    case trace
    case report
    case replay
    case buildProduct
}

public enum ToolArtifactValidationStatus: String, CaseIterable, Codable, Hashable, Sendable {
    case notChecked
    case expected
    case valid
    case missing
    case stale
    case invalid
}

public struct ToolArtifactHint: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var path: String
    public var kind: ToolArtifactKind
    public var provenance: String?
    public var validationStatus: ToolArtifactValidationStatus
    public var note: String?

    public init(
        id: String? = nil,
        path: String,
        kind: ToolArtifactKind = .unknown,
        provenance: String? = nil,
        validationStatus: ToolArtifactValidationStatus = .expected,
        note: String? = nil
    ) {
        self.id = id ?? path
        self.path = path
        self.kind = kind
        self.provenance = provenance
        self.validationStatus = validationStatus
        self.note = note
    }
}

public enum ToolCommandCategory: String, CaseIterable, Codable, Hashable, Sendable {
    case readOnly
    case validation
    case capture
    case export
    case rebuild
    case training
    case submit
}

public enum ToolBackendRequirementKind: String, CaseIterable, Codable, Hashable, Sendable {
    case sourceBackedCMakeTarget
    case sourceMissingBackend
    case externalScript
    case fixtureOnly
    case documentOnly
}

public struct ToolBackendRequirement: Codable, Hashable, Sendable {
    public var kind: ToolBackendRequirementKind
    public var targetName: String?
    public var executablePath: String?
    public var scriptPath: String?
    public var note: String?

    public init(
        kind: ToolBackendRequirementKind,
        targetName: String? = nil,
        executablePath: String? = nil,
        scriptPath: String? = nil,
        note: String? = nil
    ) {
        self.kind = kind
        self.targetName = targetName
        self.executablePath = executablePath
        self.scriptPath = scriptPath
        self.note = note
    }

    public static func externalScript(_ scriptPath: String, note: String? = nil) -> ToolBackendRequirement {
        ToolBackendRequirement(kind: .externalScript, scriptPath: scriptPath, note: note)
    }

    public static func documentOnly(_ note: String? = nil) -> ToolBackendRequirement {
        ToolBackendRequirement(kind: .documentOnly, note: note)
    }
}

public enum ToolCommandParameterKind: String, CaseIterable, Codable, Hashable, Sendable {
    case string
    case boolean
    case integer
    case number
    case enumeration = "enum"
    case repoRelativeInputPath
    case safeOutputPath
}

public struct ToolCommandParameter: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var label: String
    public var kind: ToolCommandParameterKind
    public var isRequired: Bool
    public var defaultValue: String?
    public var allowedValues: [String]
    public var valueDisplayNames: [String: String]?
    public var minimum: Double?
    public var maximum: Double?
    public var argumentTemplate: [String]
    public var help: String?

    public init(
        id: String,
        label: String,
        kind: ToolCommandParameterKind,
        isRequired: Bool = false,
        defaultValue: String? = nil,
        allowedValues: [String] = [],
        valueDisplayNames: [String: String]? = nil,
        minimum: Double? = nil,
        maximum: Double? = nil,
        argumentTemplate: [String],
        help: String? = nil
    ) {
        self.id = id
        self.label = label
        self.kind = kind
        self.isRequired = isRequired
        self.defaultValue = defaultValue
        self.allowedValues = allowedValues
        self.valueDisplayNames = valueDisplayNames
        self.minimum = minimum
        self.maximum = maximum
        self.argumentTemplate = argumentTemplate
        self.help = help
    }

    public static func enumeration(
        id: String,
        label: String,
        values: [String],
        defaultValue: String? = nil,
        valueDisplayNames: [String: String]? = nil,
        argumentTemplate: [String],
        isRequired: Bool = false,
        help: String? = nil
    ) -> ToolCommandParameter {
        ToolCommandParameter(
            id: id,
            label: label,
            kind: .enumeration,
            isRequired: isRequired,
            defaultValue: defaultValue,
            allowedValues: values,
            valueDisplayNames: valueDisplayNames,
            argumentTemplate: argumentTemplate,
            help: help
        )
    }

    public static func string(
        id: String,
        label: String,
        defaultValue: String? = nil,
        argumentTemplate: [String],
        isRequired: Bool = false,
        help: String? = nil
    ) -> ToolCommandParameter {
        ToolCommandParameter(
            id: id,
            label: label,
            kind: .string,
            isRequired: isRequired,
            defaultValue: defaultValue,
            argumentTemplate: argumentTemplate,
            help: help
        )
    }

    public static func boundedNumber(
        id: String,
        label: String,
        defaultValue: String? = nil,
        minimum: Double? = nil,
        maximum: Double? = nil,
        argumentTemplate: [String],
        isInteger: Bool = false,
        isRequired: Bool = false,
        help: String? = nil
    ) -> ToolCommandParameter {
        ToolCommandParameter(
            id: id,
            label: label,
            kind: isInteger ? .integer : .number,
            isRequired: isRequired,
            defaultValue: defaultValue,
            minimum: minimum,
            maximum: maximum,
            argumentTemplate: argumentTemplate,
            help: help
        )
    }

    public static func repoRelativeInputPath(
        id: String,
        label: String,
        defaultValue: String? = nil,
        argumentTemplate: [String],
        isRequired: Bool = true,
        help: String? = nil
    ) -> ToolCommandParameter {
        ToolCommandParameter(
            id: id,
            label: label,
            kind: .repoRelativeInputPath,
            isRequired: isRequired,
            defaultValue: defaultValue,
            argumentTemplate: argumentTemplate,
            help: help
        )
    }

    public static func safeOutputPath(
        id: String,
        label: String,
        defaultValue: String? = nil,
        argumentTemplate: [String],
        isRequired: Bool = true,
        help: String? = nil
    ) -> ToolCommandParameter {
        ToolCommandParameter(
            id: id,
            label: label,
            kind: .safeOutputPath,
            isRequired: isRequired,
            defaultValue: defaultValue,
            argumentTemplate: argumentTemplate,
            help: help
        )
    }
}

public struct ToolCommand: Hashable, Identifiable, Sendable {
    public let id: String
    public var label: String
    public var category: ToolCommandCategory
    public var backendRequirement: ToolBackendRequirement?
    public var executableCandidates: [String]
    public var arguments: [String]
    public var parameters: [ToolCommandParameter]
    public var workingDirectory: String?
    public var environment: [String: String]
    public var outputArtifactHints: [String]
    public var outputArtifacts: [ToolArtifactHint]
    public var buildHint: String?

    public init(
        id: String,
        label: String,
        category: ToolCommandCategory = .readOnly,
        backendRequirement: ToolBackendRequirement? = nil,
        executableCandidates: [String] = [],
        arguments: [String] = [],
        parameters: [ToolCommandParameter] = [],
        workingDirectory: String? = nil,
        environment: [String: String] = [:],
        outputArtifactHints: [String] = [],
        outputArtifacts: [ToolArtifactHint] = [],
        buildHint: String? = nil
    ) {
        self.id = id
        self.label = label
        self.category = category
        self.backendRequirement = backendRequirement
        self.executableCandidates = executableCandidates
        self.arguments = arguments
        self.parameters = parameters
        self.workingDirectory = workingDirectory
        self.environment = environment
        self.outputArtifactHints = outputArtifactHints
        self.outputArtifacts = outputArtifacts + outputArtifactHints.map { ToolArtifactHint(path: $0) }
        self.buildHint = buildHint
    }
}

public enum ToolCapability: Hashable, Sendable {
    case available(executablePath: String)
    case missingExecutable(candidates: [String], buildHint: String?)
    case missingArtifact(path: String, hint: String?)
    case disabled(reason: String)
    case running(label: String)
    case failed(reason: String)

    public var statusLabel: String {
        switch self {
        case .available: "Ready"
        case .missingExecutable: "Missing"
        case .missingArtifact: "Missing"
        case .disabled: "Idle"
        case .running: "Running"
        case .failed: "Failed"
        }
    }

    public var detail: String {
        switch self {
        case .available(let path): path
        case .missingExecutable(let candidates, let hint): (hint.map { "\($0)\n" } ?? "") + candidates.joined(separator: "\n")
        case .missingArtifact(let path, let hint): [path, hint].compactMap { $0 }.joined(separator: "\n")
        case .disabled(let reason): reason
        case .running(let label): label
        case .failed(let reason): reason
        }
    }

    public var symbolName: String {
        switch self {
        case .available: "checkmark.seal"
        case .missingExecutable, .missingArtifact: "exclamationmark.triangle"
        case .disabled: "circle"
        case .running: "play.circle"
        case .failed: "xmark.octagon"
        }
    }
}

public enum ToolRunState: Hashable, Sendable {
    case idle
    case running(commandID: String, label: String, startedAt: Date)
    case succeeded(commandID: String, label: String, exitCode: Int32, durationSeconds: TimeInterval, combinedLog: String)
    case failed(commandID: String, label: String, exitCode: Int32?, durationSeconds: TimeInterval?, combinedLog: String, reason: String? = nil)
    case cancelled(commandID: String, label: String, durationSeconds: TimeInterval?, combinedLog: String)

    public var isRunning: Bool {
        if case .running = self { true } else { false }
    }

    public var statusLabel: String {
        switch self {
        case .idle: "Idle"
        case .running: "Running"
        case .succeeded: "Done"
        case .failed: "Failed"
        case .cancelled: "Stopped"
        }
    }

    public var detail: String {
        switch self {
        case .idle: "No active run."
        case .running(_, let label, _): label
        case .succeeded(_, let label, _, let duration, _): "\(label), \(String(format: "%.1f", duration))s"
        case .failed(_, let label, let code, _, _, let reason): [label, code.map { "exit \($0)" }, reason].compactMap { $0 }.joined(separator: ", ")
        case .cancelled(_, let label, _, _): label
        }
    }
}

@MainActor
public final class LiveLog: ObservableObject {
    @Published public private(set) var text: String = ""
    public let maxCharacters: Int

    public init(maxCharacters: Int = 64_000) {
        self.maxCharacters = maxCharacters
    }

    public func append(_ value: String) {
        text += value
        if text.count > maxCharacters {
            text.removeFirst(text.count - maxCharacters)
        }
    }

    public func clear() {
        text = ""
    }
}

public nonisolated final class ProcessOutputMonitor: @unchecked Sendable {
    public struct RunRequest: Sendable {
        public var executable: URL
        public var arguments: [String]
        public var environment: [String: String]?
        public var workingDirectory: URL?
        public var callbackQueue: DispatchQueue
        public var lineHandler: (@Sendable (String, Stream) -> Void)?
        public var rawDataHandler: (@Sendable (Data, Stream) -> Void)?
        public var progressHandler: (@Sendable (String) -> Void)?

        public init(
            executable: URL,
            arguments: [String] = [],
            environment: [String: String]? = nil,
            workingDirectory: URL? = nil,
            callbackQueue: DispatchQueue = .main,
            lineHandler: (@Sendable (String, Stream) -> Void)? = nil,
            rawDataHandler: (@Sendable (Data, Stream) -> Void)? = nil,
            progressHandler: (@Sendable (String) -> Void)? = nil
        ) {
            self.executable = executable
            self.arguments = arguments
            self.environment = environment
            self.workingDirectory = workingDirectory
            self.callbackQueue = callbackQueue
            self.lineHandler = lineHandler
            self.rawDataHandler = rawDataHandler
            self.progressHandler = progressHandler
        }
    }

    public enum Stream: Sendable { case stdout, stderr }

    public struct RunResult: Sendable {
        public let exitCode: Int32
        public let durationSeconds: TimeInterval
        public let combinedLog: String
        public var succeeded: Bool { exitCode == 0 }
    }

    private let queue = DispatchQueue(label: "neural.cloth.process-monitor")
    private var process: Process?
    private var logBuffer = ""

    public init() {}

    public func run(_ request: RunRequest, completion: @escaping @Sendable (Result<RunResult, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let started = Date()
            let proc = Process()
            proc.executableURL = request.executable
            proc.arguments = request.arguments
            proc.currentDirectoryURL = request.workingDirectory
            if let environment = request.environment {
                proc.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }
            }
            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe
            self.attach(outPipe, stream: .stdout, request: request)
            self.attach(errPipe, stream: .stderr, request: request)
            do {
                try self.queue.sync {
                    self.logBuffer = ""
                    self.process = proc
                    try proc.run()
                }
            } catch {
                request.callbackQueue.async { completion(.failure(error)) }
                return
            }
            proc.waitUntilExit()
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            let combined = self.queue.sync { self.logBuffer }
            self.queue.sync { self.process = nil }
            let result = RunResult(
                exitCode: proc.terminationStatus,
                durationSeconds: Date().timeIntervalSince(started),
                combinedLog: combined
            )
            request.callbackQueue.async { completion(.success(result)) }
        }
    }

    public func terminate() {
        queue.sync { process?.terminate() }
    }

    private func attach(_ pipe: Pipe, stream: Stream, request: RunRequest) {
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            request.rawDataHandler?(data, stream)
            let text = String(decoding: data, as: UTF8.self)
            self?.queue.sync { self?.logBuffer += text }
            request.lineHandler?(text, stream)
        }
    }
}

public enum RepoRootDiscovery {
    public static func locateRoot(start: URL? = nil, maxDepth: Int = 12) -> URL? {
        let markers = ["Package.swift", "Sources", "Standalone"]
        return walkUp(from: start ?? Bundle.main.bundleURL, maxDepth: maxDepth) { url in
            markers.allSatisfy { FileManager.default.fileExists(atPath: url.appendingPathComponent($0).path) }
        }
    }

    private static func walkUp(from start: URL, maxDepth: Int, match: (URL) -> Bool) -> URL? {
        var current = start.hasDirectoryPath ? start : start.deletingLastPathComponent()
        for _ in 0...maxDepth {
            if match(current) { return current }
            let parent = current.deletingLastPathComponent()
            if parent.path == current.path { return nil }
            current = parent
        }
        return nil
    }
}

@MainActor
public final class PreferencesStore: ObservableObject {
    public static let shared = PreferencesStore()
    @Published public var liquidGlassEnabled = true
    @Published public var resolvedAccent = Color.accentColor
    @Published public var preferredColorScheme: ColorScheme?

    public func applyCurrentAppearance() {}
}

public enum EvoToolsTheme {
    @MainActor public static var accent: Color { PreferencesStore.shared.resolvedAccent }
    public static let primaryLabel = Color.primary
    public static let secondaryLabel = Color.secondary
    public static let separator = Color.secondary
    public static let success = Color.green
    public static let warning = Color.orange
    public static let danger = Color.red
    public static let info = Color.blue
    public static let cornerRadius: CGFloat = 16
    public static let pillCornerRadius: CGFloat = 8
    public static let panelPadding: CGFloat = 16
    public static let panelMaterial: Material = .regularMaterial
    public static let toolbarMaterial: Material = .bar
}

public struct GlassSurface: ViewModifier {
    public var radius: CGFloat
    public var material: Material
    public var stroke: Color
    public var padding: CGFloat?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(
        radius: CGFloat = EvoToolsTheme.cornerRadius,
        material: Material = EvoToolsTheme.panelMaterial,
        stroke: Color = EvoToolsTheme.separator.opacity(0.35),
        padding: CGFloat? = nil
    ) {
        self.radius = radius
        self.material = material
        self.stroke = stroke
        self.padding = padding
    }

    @MainActor public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let view = Group {
            if PreferencesStore.shared.liquidGlassEnabled && !reduceTransparency {
                content.glassEffect(.regular.interactive(), in: shape).clipShape(shape)
            } else {
                content
                    .background(Color(NSColor.controlBackgroundColor), in: shape)
                    .overlay(shape.stroke(stroke.opacity(0.7), lineWidth: 0.75))
                    .clipShape(shape)
            }
        }
        if let padding {
            view.padding(padding)
        } else {
            view
        }
    }
}

public enum EvoGlassButtonProminence: Sendable {
    case quiet
    case standard
    case prominent
}

public extension View {
    func glassSurface(
        radius: CGFloat = EvoToolsTheme.cornerRadius,
        material: Material = EvoToolsTheme.panelMaterial,
        stroke: Color = EvoToolsTheme.separator.opacity(0.35),
        padding: CGFloat? = nil
    ) -> some View {
        modifier(GlassSurface(radius: radius, material: material, stroke: stroke, padding: padding))
    }

    func glassPill() -> some View {
        glassSurface(radius: EvoToolsTheme.pillCornerRadius, material: EvoToolsTheme.toolbarMaterial)
    }

    func evoGlassButtonStyle(_ prominence: EvoGlassButtonProminence = .standard) -> some View {
        switch prominence {
        case .quiet:
            return AnyView(buttonStyle(.plain))
        case .standard:
            return AnyView(buttonStyle(.bordered))
        case .prominent:
            return AnyView(buttonStyle(.borderedProminent))
        }
    }

    func toolLayoutIdentity(_ identifier: String) -> some View {
        accessibilityIdentifier(identifier)
    }

    func toolWindowChromeMode(_ mode: ToolWindowChromeMode) -> some View {
        environment(\.toolWindowChromeMode, mode)
    }

    func toolContentScrollEdge() -> some View { self }
    func toolNotifications() -> some View { self }
    func evoDesignSystem() -> some View { self }
    func evoTextFieldChrome() -> some View {
        textFieldStyle(.roundedBorder)
    }
}

public enum ToolWindowChromeMode: Sendable {
    case standalone
    case embedded
}

private struct ToolWindowChromeModeKey: EnvironmentKey {
    static let defaultValue: ToolWindowChromeMode = .standalone
}

public extension EnvironmentValues {
    var toolWindowChromeMode: ToolWindowChromeMode {
        get { self[ToolWindowChromeModeKey.self] }
        set { self[ToolWindowChromeModeKey.self] = newValue }
    }
}

public struct StatusChip: View {
    public enum State { case success, warning, info, danger, neutral }
    let text: String
    let state: State
    let symbolName: String

    public init(_ text: String, state: State = .neutral, symbolName: String = "circle") {
        self.text = text
        self.state = state
        self.symbolName = symbolName
    }

    public var body: some View {
        Label(text, systemImage: symbolName)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .foregroundStyle(color)
            .glassSurface(radius: 8, material: EvoToolsTheme.toolbarMaterial)
    }

    private var color: Color {
        switch state {
        case .success: EvoToolsTheme.success
        case .warning: EvoToolsTheme.warning
        case .info: EvoToolsTheme.info
        case .danger: EvoToolsTheme.danger
        case .neutral: EvoToolsTheme.secondaryLabel
        }
    }
}

public struct ToolStatusBar: View {
    public let capability: ToolCapability?
    public let runState: ToolRunState?
    public let compact: Bool

    public init(capability: ToolCapability? = nil, runState: ToolRunState? = nil, compact: Bool = false) {
        self.capability = capability
        self.runState = runState
        self.compact = compact
    }

    public var body: some View {
        HStack(spacing: 6) {
            if let capability {
                StatusChip(compact ? capability.statusLabel : "Capability: \(capability.statusLabel)", state: .neutral, symbolName: capability.symbolName)
                    .help(capability.detail)
            }
            if let runState {
                StatusChip(compact ? runState.statusLabel : "Run: \(runState.statusLabel)", state: runState.isRunning ? .info : .neutral, symbolName: runState.isRunning ? "play.circle" : "circle")
                    .help(runState.detail)
            }
        }
    }
}

public struct ToolWindow<Header: View, Content: View>: View {
    public let metadata: ToolMetadata
    public let header: () -> Header
    public let content: () -> Content

    public init(
        metadata: ToolMetadata,
        @ViewBuilder header: @escaping () -> Header = { EmptyView() },
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.metadata = metadata
        self.header = header
        self.content = content
    }

    public var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: metadata.symbolName)
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(EvoToolsTheme.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text(metadata.displayName)
                        .font(.headline)
                    Text(metadata.summary)
                        .font(.caption)
                        .foregroundStyle(EvoToolsTheme.secondaryLabel)
                        .lineLimit(1)
                }
                Spacer(minLength: 16)
                header()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassSurface(radius: 16, material: EvoToolsTheme.toolbarMaterial)

            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(12)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

public struct ViewportPane<Content: View>: View {
    public let title: String
    public let symbolName: String
    public let content: () -> Content

    public init(title: String, symbolName: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.symbolName = symbolName
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbolName)
                .font(.headline)
                .foregroundStyle(EvoToolsTheme.primaryLabel)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(14)
    }
}

public struct InspectorColumn<Content: View>: View {
    public let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(12)
        }
    }
}

public struct HonestStartView<Actions: View>: View {
    public let symbolName: String
    public let title: String
    public let message: String
    public let backendStatus: String?
    public let schemaHint: String?
    public let actions: () -> Actions

    public init(
        symbolName: String,
        title: String,
        message: String,
        backendStatus: String? = nil,
        schemaHint: String? = nil,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.symbolName = symbolName
        self.title = title
        self.message = message
        self.backendStatus = backendStatus
        self.schemaHint = schemaHint
        self.actions = actions
    }
}

public extension HonestStartView where Actions == EmptyView {
    init(
        symbolName: String,
        title: String,
        message: String,
        backendStatus: String? = nil,
        schemaHint: String? = nil
    ) {
        self.symbolName = symbolName
        self.title = title
        self.message = message
        self.backendStatus = backendStatus
        self.schemaHint = schemaHint
        self.actions = { EmptyView() }
    }
}

public extension HonestStartView {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbolName)
                .font(.headline)
            Text(message)
                .font(.callout)
                .foregroundStyle(EvoToolsTheme.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            if let backendStatus, !backendStatus.isEmpty {
                Text(backendStatus)
                    .font(.caption.monospaced())
                    .foregroundStyle(EvoToolsTheme.secondaryLabel)
            }
            if let schemaHint, !schemaHint.isEmpty {
                Text(schemaHint)
                    .font(.caption)
                    .foregroundStyle(EvoToolsTheme.secondaryLabel)
            }
            actions()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassSurface(radius: 12)
    }
}

public struct EvoMetricCard: View {
    public let title: String
    public let value: String
    public let delta: String?

    public init(title: String, value: String, delta: String? = nil) {
        self.title = title
        self.value = value
        self.delta = delta
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(EvoToolsTheme.secondaryLabel)
            Text(value)
                .font(.headline.monospacedDigit())
            if let delta {
                Text(delta)
                    .font(.caption2)
                    .foregroundStyle(EvoToolsTheme.secondaryLabel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .glassSurface(radius: 8)
    }
}

public struct ErrorBanner: View {
    public enum Kind: Sendable { case error, warning, info, success }
    public let message: String
    public let kind: Kind

    public init(message: String, kind: Kind = .error) {
        self.message = message
        self.kind = kind
    }

    public var body: some View {
        Label(message, systemImage: symbol)
            .font(.callout)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var color: Color {
        switch kind {
        case .error: EvoToolsTheme.danger
        case .warning: EvoToolsTheme.warning
        case .info: EvoToolsTheme.info
        case .success: EvoToolsTheme.success
        }
    }

    private var symbol: String {
        switch kind {
        case .error: "xmark.octagon"
        case .warning: "exclamationmark.triangle"
        case .info: "info.circle"
        case .success: "checkmark.seal"
        }
    }
}

public struct LiveLogView: View {
    @ObservedObject public var log: LiveLog
    public var minHeight: CGFloat
    public var title: String

    public init(log: LiveLog, minHeight: CGFloat = 160, title: String = "Log") {
        self.log = log
        self.minHeight = minHeight
        self.title = title
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(EvoToolsTheme.secondaryLabel)
            ScrollView {
                Text(log.text.isEmpty ? "No output yet." : log.text)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(minHeight: minHeight)
        }
        .padding(10)
        .glassSurface(radius: 8)
    }
}

@MainActor
public struct NativeToolActions {
    public var run: (() -> Void)?
    public var stop: (() -> Void)?
    public var refresh: (() -> Void)?
    public var validate: (() -> Void)?
    public var revealArtifact: (() -> Void)?
    public var copyCommand: (() -> Void)?
    public var openReport: (() -> Void)?

    public init(
        run: (() -> Void)? = nil,
        stop: (() -> Void)? = nil,
        refresh: (() -> Void)? = nil,
        validate: (() -> Void)? = nil,
        revealArtifact: (() -> Void)? = nil,
        copyCommand: (() -> Void)? = nil,
        openReport: (() -> Void)? = nil
    ) {
        self.run = run
        self.stop = stop
        self.refresh = refresh
        self.validate = validate
        self.revealArtifact = revealArtifact
        self.copyCommand = copyCommand
        self.openReport = openReport
    }
}

private struct NativeToolActionsFocusedKey: FocusedValueKey {
    typealias Value = NativeToolActions
}

public extension FocusedValues {
    @MainActor var nativeToolActions: NativeToolActions? {
        get { self[NativeToolActionsFocusedKey.self] }
        set { self[NativeToolActionsFocusedKey.self] = newValue }
    }
}

public final class EvoToolsStandaloneAppDelegate: NSObject, NSApplicationDelegate {
    public func applicationDidFinishLaunching(_ notification: Notification) {
        PreferencesStore.shared.applyCurrentAppearance()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

public struct StandaloneToolScene<Content: View>: Scene {
    public let title: String
    public let id: String
    public let minWidth: CGFloat
    public let minHeight: CGFloat
    public let defaultWidth: CGFloat
    public let defaultHeight: CGFloat
    public let content: () -> Content

    public var body: some Scene {
        WindowGroup(title, id: id) {
            content()
                .frame(minWidth: minWidth, minHeight: minHeight)
                .tint(PreferencesStore.shared.resolvedAccent)
                .preferredColorScheme(PreferencesStore.shared.preferredColorScheme)
                .environmentObject(PreferencesStore.shared)
        }
        .defaultSize(width: defaultWidth, height: defaultHeight)
        .windowResizability(.contentSize)
        .windowToolbarStyle(.unifiedCompact)
    }
}

@MainActor public func makeStandaloneToolScene<Content: View>(
    title: String,
    id: String = "main",
    minWidth: CGFloat = 1180,
    minHeight: CGFloat = 760,
    defaultWidth: CGFloat = 1380,
    defaultHeight: CGFloat = 840,
    @ViewBuilder content: @escaping () -> Content
) -> some Scene {
    StandaloneToolScene(
        title: title,
        id: id,
        minWidth: minWidth,
        minHeight: minHeight,
        defaultWidth: defaultWidth,
        defaultHeight: defaultHeight,
        content: content
    )
}
