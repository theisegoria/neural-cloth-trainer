@_exported import EvoToolsCommon
import AppIntents
import Foundation

public struct EvoToolIntentPlan: Sendable, Hashable {
    public var id: String
    public var summary: String
    public var toolID: String?
    public var commandID: String?
    public var proposedArguments: [String]
    public var requiresHumanConfirmation: Bool
    public var warnings: [String]

    public init(
        id: String,
        summary: String,
        toolID: String? = nil,
        commandID: String? = nil,
        proposedArguments: [String] = [],
        requiresHumanConfirmation: Bool = false,
        warnings: [String] = []
    ) {
        self.id = id
        self.summary = summary
        self.toolID = toolID
        self.commandID = commandID
        self.proposedArguments = proposedArguments
        self.requiresHumanConfirmation = requiresHumanConfirmation
        self.warnings = warnings
    }
}

@MainActor
public final class EvoIntentRouter {
    public static let shared = EvoIntentRouter()

    private init() {}

    public func requestOpen(toolID: String, plan: EvoToolIntentPlan) {}
}
