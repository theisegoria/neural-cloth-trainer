import AppKit
import AppIntents
import CryptoKit
import Darwin
import EvoToolsCommon
import EvoToolsIntentKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

public enum ClothTrainerKit: ToolKit {
    public static let metadata = ToolMetadata(
        id: "cloth_trainer",
        displayName: "Neural Cloth Trainer",
        summary: "Train PBNS neural cloth weights for cloth-simulated garments",
        symbolName: "tshirt.fill",
        bundleIdentifier: "dev.indietools.NeuralClothTrainer"
    )

    @MainActor public static func makeRootView() -> some View {
        ClothTrainerToolView(store: ClothTrainerStore())
    }
}

public enum ClothTrainerCommands {
    public static let workerExecutable = "tools/cloth_train/cloth_train_cli"
    public static let workerModule = "tools/cloth_train/cloth_train/cli.py"

    public static let workerModuleCommand = ToolCommand(
        id: "cloth_trainer.train_garment",
        label: "Train Cloth Garment",
        category: .training,
        backendRequirement: .externalScript(
            workerExecutable,
            note: "Wraps the local Python cloth worker and expects cloth_train.event.v1 JSON-line progress."
        ),
        executableCandidates: [workerExecutable],
        arguments: [
            "--emit-events",
            "--preset=default",
            "--out=assets/neural_cloth_weights",
        ],
        parameters: [
            .repoRelativeInputPath(
                id: "garment",
                label: "Garment",
                defaultValue: "",
                argumentTemplate: ["--garment={value}"],
                isRequired: true
            ),
            .boundedNumber(
                id: "samples",
                label: "Samples",
                defaultValue: "4000",
                minimum: 500,
                maximum: 10_000,
                argumentTemplate: ["--samples={value}"],
                isInteger: true
            ),
            .boundedNumber(
                id: "epochs",
                label: "Epochs",
                defaultValue: "200",
                minimum: 50,
                maximum: 500,
                argumentTemplate: ["--epochs={value}"],
                isInteger: true
            ),
            .boundedNumber(
                id: "learningRate",
                label: "Learning Rate",
                defaultValue: "0.0003",
                minimum: 0.00001,
                maximum: 0.01,
                argumentTemplate: ["--learning-rate={value}"]
            ),
            .string(
                id: "seed",
                label: "Seed",
                defaultValue: "0xA12",
                argumentTemplate: ["--seed={value}"]
            ),
        ],
        outputArtifacts: [
            ToolArtifactHint(
                path: "assets/neural_cloth_weights",
                kind: .directory,
                provenance: "python -m cloth_train.cli --emit-events",
                validationStatus: .expected,
                note: "Cooked .mlpackage and .cloth_weights outputs"
            ),
        ],
        buildHint: "Build evo_cloth_xpbd_runner, then run python -m cloth_train.cli --emit-events."
    )

    public static let compareWeightsCommand = ToolCommand(
        id: "cloth_trainer.compare_weights",
        label: "Compare Cloth Weights",
        category: .validation,
        backendRequirement: .externalScript(workerExecutable),
        executableCandidates: [workerExecutable],
        arguments: ["--compare", "--pose", "shoulder_twist_45deg"],
        buildHint: "Use python -m cloth_train.cli --compare for A/B displacement metrics and OBJ exports."
    )

    public static let exportInspectionMeshCommand = ToolCommand(
        id: "cloth_trainer.export_inspection_mesh",
        label: "Export Inspection Mesh",
        category: .export,
        backendRequirement: .externalScript(workerExecutable),
        executableCandidates: [workerExecutable],
        arguments: ["--inspect", "--pose", "shoulder_twist_45deg"],
        outputArtifacts: [
            ToolArtifactHint(
                path: "tools/cloth_train/output",
                kind: .directory,
                provenance: "python -m cloth_train.cli --inspect",
                validationStatus: .expected,
                note: "OBJ inspection exports"
            ),
        ],
        buildHint: "Use python -m cloth_train.cli --inspect --weights ... --garment ... --out ..."
    )

    public static let revealCookedWeightsCommand = ToolCommand(
        id: "cloth_trainer.reveal_cooked_weights",
        label: "Reveal Cooked Weights",
        category: .readOnly,
        backendRequirement: .documentOnly("Open assets/neural_cloth_weights in Finder."),
        executableCandidates: ["/usr/bin/open"],
        arguments: ["assets/neural_cloth_weights"]
    )

    public static let fullCatalogBakeCommand = ToolCommand(
        id: "cloth_trainer.full_catalog_bake",
        label: "Run Full Cloth Catalog Bake",
        category: .training,
        backendRequirement: .externalScript(
            workerExecutable,
            note: "Runs the cloth_train catalog TSV through the same JSON-line bridge."
        ),
        executableCandidates: [workerExecutable],
        arguments: ["--bake-all", "--catalog", "tools/cloth_train/catalog.tsv", "--manifest-out", "assets/neural_cloth_weights/manifest.json", "--emit-events"],
        outputArtifacts: [
            ToolArtifactHint(
                path: "assets/neural_cloth_weights/manifest.json",
                kind: .json,
                provenance: "python -m cloth_train.cli --bake-all --catalog tools/cloth_train/catalog.tsv --manifest-out assets/neural_cloth_weights/manifest.json --emit-events",
                validationStatus: .expected,
                note: "Full neural cloth weights manifest"
            ),
        ]
    )

    public static let parityLabCommand = ToolCommand(
        id: "cloth_trainer.parity_lab",
        label: "Run XPBD Parity Lab",
        category: .validation,
        backendRequirement: .externalScript(workerExecutable),
        executableCandidates: [workerExecutable],
        arguments: ["--parity-check", "--samples", "8", "--tolerance", "0.002"],
        buildHint: "Use python -m cloth_train.cli --parity-check to compare CPU and Metal XPBD sample output."
    )

    public static let catalogStatusCommand = ToolCommand(
        id: "cloth_trainer.catalog_status",
        label: "Refresh Cloth Catalog Manifest",
        category: .validation,
        backendRequirement: .externalScript(workerExecutable),
        executableCandidates: [workerExecutable],
        arguments: ["--catalog-status", "--catalog", "tools/cloth_train/catalog.tsv", "--manifest-out", "assets/neural_cloth_weights/manifest.json"],
        outputArtifacts: [
            ToolArtifactHint(
                path: "assets/neural_cloth_weights/manifest.json",
                kind: .json,
                provenance: "python -m cloth_train.cli --catalog-status --catalog tools/cloth_train/catalog.tsv",
                validationStatus: .expected,
                note: "Read-only cloth catalog health manifest"
            ),
        ],
        buildHint: "Use tools/cloth_train/cloth_train_cli --catalog-status to refresh the manifest without training."
    )

    public static let environmentProbeCommand = ToolCommand(
        id: "cloth_trainer.environment_probe",
        label: "Check Cloth Trainer Environment",
        category: .validation,
        backendRequirement: .externalScript(
            workerExecutable,
            note: "Reports Python, NumPy, PyTorch MPS, CoreML, XPBD runner, and Apple Silicon lane availability."
        ),
        executableCandidates: [workerExecutable],
        arguments: ["--verify-environment"],
        buildHint: "Use tools/cloth_train/cloth_train_cli --verify-environment to inspect the local worker stack."
    )

    public static let appleSiliconProfileCommand = ToolCommand(
        id: "cloth_trainer.apple_silicon_profile",
        label: "Inspect Apple Silicon Profile",
        category: .validation,
        backendRequirement: .externalScript(
            workerExecutable,
            note: "Reports the native M1-M5 optimization lane, MPS memory policy, NEON/Accelerate/ANE availability, and recommended training defaults."
        ),
        executableCandidates: [workerExecutable],
        arguments: ["--apple-silicon-profile"],
        buildHint: "Use tools/cloth_train/cloth_train_cli --apple-silicon-profile to inspect the active Apple Silicon training lane."
    )

    public static let registeredCommands: [ToolCommand] = [
        workerModuleCommand,
        compareWeightsCommand,
        exportInspectionMeshCommand,
        revealCookedWeightsCommand,
        fullCatalogBakeCommand,
        parityLabCommand,
        catalogStatusCommand,
        environmentProbeCommand,
        appleSiliconProfileCommand,
    ]
}

public struct ClothTrainingConfig: Codable, Hashable, Sendable {
    public enum Backend: String, Codable, CaseIterable, Identifiable, Sendable {
        case auto
        case metal
        case cpu

        public var id: String { rawValue }
        public var displayName: String {
            switch self {
            case .auto: return "Auto"
            case .metal: return "Metal XPBD"
            case .cpu: return "CPU"
            }
        }
    }

    public enum AppleSiliconTier: String, Codable, CaseIterable, Identifiable, Sendable {
        case auto
        case m1
        case m2
        case m3
        case m4
        case m5

        public var id: String { rawValue }
        public var displayName: String {
            switch self {
            case .auto: return "Auto"
            case .m1: return "M1"
            case .m2: return "M2"
            case .m3: return "M3"
            case .m4: return "M4"
            case .m5: return "M5"
            }
        }

        public var estimateMultiplier: Double {
            switch self {
            case .auto: return 1.25
            case .m1: return 2.35
            case .m2: return 1.85
            case .m3: return 1.35
            case .m4: return 1.12
            case .m5: return 1.0
            }
        }
    }

    public enum MPSMemoryMode: String, Codable, CaseIterable, Identifiable, Sendable {
        case conservative
        case balanced
        case performance

        public var id: String { rawValue }
        public var displayName: String {
            switch self {
            case .conservative: return "Conservative"
            case .balanced: return "Balanced"
            case .performance: return "Performance"
            }
        }

        public var highWatermark: String {
            switch self {
            case .conservative: return "0.72"
            case .balanced: return "0.86"
            case .performance: return "0.94"
            }
        }

        public var lowWatermark: String {
            switch self {
            case .conservative: return "0.60"
            case .balanced: return "0.74"
            case .performance: return "0.82"
            }
        }
    }

    public var sampleCount: Int = 4_000
    public var epochCount: Int = 200
    public var batchSize: Int = 64
    public var learningRate: Double = 0.0003
    public var weightDecay: Double = 0.00001
    public var seed: String = "0xA12"
    public var backend: Backend = .auto
    public var appleSiliconTier: AppleSiliconTier = .auto
    public var mpsMemoryMode: MPSMemoryMode = .balanced
    public var resumeFromCache: Bool = true
    public var reconLossWeight: Double = 1.0
    public var strainLossWeight: Double = 0.1
    public var bendLossWeight: Double = 0.05
    public var collisionLossWeight: Double = 1.0

    public init() {}

    public static let quick: ClothTrainingConfig = {
        var config = ClothTrainingConfig()
        config.sampleCount = 1_000
        config.epochCount = 50
        return config
    }()

    public static let defaultCommit = ClothTrainingConfig()

    public static let quality: ClothTrainingConfig = {
        var config = ClothTrainingConfig()
        config.sampleCount = 8_000
        config.epochCount = 400
        config.batchSize = 64
        return config
    }()

    public var estimatedMinutesOnM5: Int {
        estimatedMinutes(on: .m5)
    }

    public func estimatedMinutes(on tier: AppleSiliconTier) -> Int {
        let sampleMinutes = Double(sampleCount) * 0.00625
        let epochMinutes = Double(epochCount) * Double(sampleCount) / 32_000.0
        return max(1, Int(((sampleMinutes + epochMinutes) * tier.estimateMultiplier).rounded()))
    }

    public var appleSiliconEstimateSummary: String {
        "M1 ~\(estimatedMinutes(on: .m1))m · M3 ~\(estimatedMinutes(on: .m3))m · M5 ~\(estimatedMinutes(on: .m5))m"
    }

    public func workerArguments(garment: GarmentRecord, outputDirectory: URL) -> [String] {
        [
            "--emit-events",
            "--garment", garment.url.path,
            "--out", outputDirectory.path,
            "--samples", "\(sampleCount)",
            "--epochs", "\(epochCount)",
            "--batch-size", "\(batchSize)",
            "--learning-rate", Self.decimal(learningRate),
            "--weight-decay", Self.decimal(weightDecay),
            "--seed", seed,
            "--backend", backend.rawValue,
            "--apple-silicon-tier", appleSiliconTier.rawValue,
            "--mps-memory", mpsMemoryMode.rawValue,
        ] + (resumeFromCache ? ["--resume"] : [])
    }

    public func launchArguments(garment: GarmentRecord, outputDirectory: URL) -> [String] {
        let workerArgs = workerArguments(garment: garment, outputDirectory: outputDirectory)
        let encodedArgs = (try? JSONSerialization.data(withJSONObject: workerArgs))
            .map { $0.base64EncodedString() } ?? ""
        let code = """
        import base64
        import json
        try:
            import torch
            print("[cloth-train] torch", torch.__version__, "mps", torch.backends.mps.is_available(), flush=True)
        except Exception as torch_error:
            print("[cloth-train] torch unavailable; NumPy fallback", repr(torch_error), flush=True)
        import sys
        sys.path.insert(0, "tools/cloth_train")
        from cloth_train.cli import main
        worker_args = json.loads(base64.b64decode("\(encodedArgs)").decode("utf-8"))
        raise SystemExit(main(worker_args))
        """
        return ["-c", code]
    }

    private static func decimal(_ value: Double) -> String {
        String(format: "%.8g", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    public func shellCommand(
        garment: GarmentRecord,
        outputDirectory: URL,
        python: URL? = nil,
        repoRoot: URL? = nil
    ) -> String {
        var tokens: [String] = []
        if let repoRoot {
            tokens.append("cd")
            tokens.append(Self.shellQuote(repoRoot.path))
            tokens.append("&&")
        }
        tokens.append("PYTHONPATH=tools/cloth_train")
        tokens.append(Self.shellQuote(python?.path ?? "python3"))
        tokens.append("-m")
        tokens.append("cloth_train.cli")
        tokens.append(contentsOf: workerArguments(garment: garment, outputDirectory: outputDirectory).map(Self.shellQuote))
        return tokens.joined(separator: " ")
    }

    public static func shellQuote(_ value: String) -> String {
        guard !value.isEmpty else { return "''" }
        let safeCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-")
        if value.unicodeScalars.allSatisfy({ safeCharacters.contains($0) }) {
            return value
        }
        return "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

public enum ClothTrainingPreset: String, CaseIterable, Identifiable, Sendable {
    case quiet
    case quick
    case interactive
    case `default`
    case quality
    case overnight
    case maxQuality
    case custom

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .quiet: return "Quiet"
        case .quick: return "Quick"
        case .interactive: return "Interactive"
        case .default: return "Default"
        case .quality: return "Quality"
        case .overnight: return "Overnight"
        case .maxQuality: return "Max Quality"
        case .custom: return "Custom"
        }
    }

    public var config: ClothTrainingConfig? {
        switch self {
        case .quiet:
            var config = ClothTrainingConfig.quick
            config.sampleCount = 500
            config.epochCount = 25
            config.batchSize = 32
            config.backend = .cpu
            config.appleSiliconTier = .m1
            config.mpsMemoryMode = .conservative
            return config
        case .quick: return .quick
        case .interactive:
            var config = ClothTrainingConfig()
            config.sampleCount = 2_000
            config.epochCount = 100
            config.batchSize = 64
            config.backend = .auto
            config.mpsMemoryMode = .balanced
            return config
        case .default: return .defaultCommit
        case .quality: return .quality
        case .overnight:
            var config = ClothTrainingConfig.quality
            config.sampleCount = 16_000
            config.epochCount = 800
            config.batchSize = 128
            config.appleSiliconTier = .m4
            config.mpsMemoryMode = .performance
            return config
        case .maxQuality:
            var config = ClothTrainingConfig.quality
            config.sampleCount = 24_000
            config.epochCount = 1_200
            config.batchSize = 256
            config.learningRate = 0.0002
            config.appleSiliconTier = .m5
            config.mpsMemoryMode = .performance
            return config
        case .custom: return nil
        }
    }
}

public enum ClothTrainerTab: String, CaseIterable, Identifiable, Sendable {
    case viewport
    case queue
    case cooked
    case compare
    case lab

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .viewport: return "Viewport"
        case .queue: return "Queue"
        case .cooked: return "Cooked"
        case .compare: return "Compare"
        case .lab: return "Lab"
        }
    }
}

public struct GarmentRecord: Identifiable, Codable, Hashable, Sendable {
    public enum TrainingState: String, Codable, Sendable {
        case missing
        case trained
        case stale
    }

    public var id: String
    public var displayName: String
    public var url: URL
    public var sourceHash: String
    public var vertexCount: Int
    public var isEligible: Bool
    public var ineligibilityReason: String?
    public var trainingState: TrainingState
    public var lastTrained: Date?
    public var cookedDirectory: URL?
}

public struct CookedWeightRecord: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var garmentID: String
    public var url: URL
    public var kind: String
    public var sizeBytes: Int64
    public var modifiedAt: Date?
    public var hash: String?
}

public enum ClothTrainingQueueState: String, Codable, Hashable, Sendable {
    case pending
    case running
    case succeeded
    case failed
    case cancelled

    public var displayName: String {
        switch self {
        case .pending: return "pending"
        case .running: return "running"
        case .succeeded: return "done"
        case .failed: return "failed"
        case .cancelled: return "cancelled"
        }
    }
}

public struct ClothTrainingQueueItem: Identifiable, Codable, Hashable, Sendable {
    public var id = UUID()
    public var garmentID: String
    public var displayName: String
    public var sourceHash: String
    public var trainingStateAtQueue: GarmentRecord.TrainingState
    public var samples: Int
    public var epochs: Int
    public var backend: ClothTrainingConfig.Backend
    public var state: ClothTrainingQueueState = .pending
    public var startedAt: Date?
    public var finishedAt: Date?
    public var latestLoss: Double?
    public var message: String?
}

public struct ClothTrainingQueueSummary: Codable, Hashable, Sendable {
    public var total: Int
    public var succeeded: Int
    public var failed: Int
    public var cancelled: Int
    public var durationSeconds: TimeInterval?
}

public struct ClothComparisonReport: Codable, Hashable, Sendable {
    public static let schema = "cloth_train.compare.v1"
    public var schema: String
    public var garmentID: UInt32
    public var garmentName: String
    public var pose: String
    public var left: String
    public var right: String
    public var leftHash: String
    public var rightHash: String
    public var meanDeltaMeters: Double
    public var rmsDeltaMeters: Double
    public var maxDeltaMeters: Double
    public var vertexCount: Int
    public var leftOBJ: String
    public var rightOBJ: String

    private enum CodingKeys: String, CodingKey {
        case schema
        case garmentID = "garment_id"
        case garmentName = "garment_name"
        case pose
        case left
        case right
        case leftHash = "left_hash"
        case rightHash = "right_hash"
        case meanDeltaMeters = "mean_delta_m"
        case rmsDeltaMeters = "rms_delta_m"
        case maxDeltaMeters = "max_delta_m"
        case vertexCount = "vertex_count"
        case leftOBJ = "left_obj"
        case rightOBJ = "right_obj"
    }
}

public struct ClothParityReport: Codable, Hashable, Sendable {
    public static let schema = "cloth_train.parity.v1"
    public var schema: String
    public var garmentID: UInt32
    public var garmentName: String
    public var samples: Int
    public var toleranceMeters: Double
    public var runner: String
    public var status: String
    public var meanDeltaMeters: Double?
    public var rmsDeltaMeters: Double?
    public var maxDeltaMeters: Double?
    public var comparedSamples: Int
    public var error: String?

    private enum CodingKeys: String, CodingKey {
        case schema
        case garmentID = "garment_id"
        case garmentName = "garment_name"
        case samples
        case toleranceMeters = "tolerance_m"
        case runner
        case status
        case meanDeltaMeters = "mean_delta_m"
        case rmsDeltaMeters = "rms_delta_m"
        case maxDeltaMeters = "max_delta_m"
        case comparedSamples = "compared_samples"
        case error
    }
}

public struct ClothCatalogManifestRow: Codable, Hashable, Sendable, Identifiable {
    public var id: String { garmentPath }
    public var garmentPath: String
    public var outDir: String
    public var clothWeightsPath: String
    public var mlpackagePath: String
    public var trainingLogPath: String
    public var garmentID: UInt32?
    public var garmentName: String?
    public var vertexCount: Int?
    public var state: String
    public var clothWeightsBytes: Int64?
    public var clothWeightsMtime: Double?
    public var mlpackageStatus: String?
    public var weightsHash: String?
    public var trainingBackend: String?
    public var finalEpochLoss: Double?
    public var error: String?

    private enum CodingKeys: String, CodingKey {
        case garmentPath = "garment_path"
        case outDir = "out_dir"
        case clothWeightsPath = "cloth_weights_path"
        case mlpackagePath = "mlpackage_path"
        case trainingLogPath = "training_log_path"
        case garmentID = "garment_id"
        case garmentName = "garment_name"
        case vertexCount = "vertex_count"
        case state
        case clothWeightsBytes = "cloth_weights_bytes"
        case clothWeightsMtime = "cloth_weights_mtime"
        case mlpackageStatus = "mlpackage_status"
        case weightsHash = "weights_hash"
        case trainingBackend = "training_backend"
        case finalEpochLoss = "final_epoch_loss"
        case error
    }
}

public struct ClothCatalogManifestReport: Codable, Hashable, Sendable {
    public static let schema = "cloth_train.catalog.v1"
    public var schema: String
    public var catalog: String
    public var manifestPath: String
    public var generatedAtUnix: Double
    public var total: Int
    public var trained: Int
    public var stale: Int
    public var missing: Int
    public var error: Int
    public var appleSilicon: ClothAppleSiliconProfile?
    public var rows: [ClothCatalogManifestRow]

    private enum CodingKeys: String, CodingKey {
        case schema
        case catalog
        case manifestPath = "manifest_path"
        case generatedAtUnix = "generated_at_unix"
        case total
        case trained
        case stale
        case missing
        case error
        case appleSilicon = "apple_silicon"
        case rows
    }
}

public struct ClothAppleSiliconProfile: Codable, Hashable, Sendable {
    public static let schema = "cloth_train.apple_silicon_profile.v1"
    public var schema: String
    public var appleSilicon: Bool
    public var machine: String
    public var chipName: String
    public var chipTier: String
    public var memoryGB: Int
    public var logicalCPUs: Int
    public var physicalCPUs: Int?
    public var performanceCPUs: Int
    public var efficiencyCPUs: Int
    public var mpsMemoryMode: String
    public var supportsNEON: Bool
    public var supportsAccelerate: Bool
    public var supportsANEInference: Bool
    public var supportsM5GPUNeuralAccelerators: Bool
    public var recommendedPreset: String
    public var recommendedSamples: Int
    public var recommendedEpochs: Int
    public var recommendedBatchSize: Int
    public var recommendedXPBDBackend: String
    public var workerThreads: Int
    public var coreMLComputeUnits: String
    public var aneTraining: Bool
    public var torchAvailable: Bool?
    public var torchMPSAvailable: Bool?
    public var coreMLToolsAvailable: Bool?
    public var environment: [String: String]
    public var notes: [String]

    private enum CodingKeys: String, CodingKey {
        case schema
        case appleSilicon = "apple_silicon"
        case machine
        case chipName = "chip_name"
        case chipTier = "chip_tier"
        case memoryGB = "memory_gb"
        case logicalCPUs = "logical_cpus"
        case physicalCPUs = "physical_cpus"
        case performanceCPUs = "performance_cpus"
        case efficiencyCPUs = "efficiency_cpus"
        case mpsMemoryMode = "mps_memory_mode"
        case supportsNEON = "supports_neon"
        case supportsAccelerate = "supports_accelerate"
        case supportsANEInference = "supports_ane_inference"
        case supportsM5GPUNeuralAccelerators = "supports_m5_gpu_neural_accelerators"
        case recommendedPreset = "recommended_preset"
        case recommendedSamples = "recommended_samples"
        case recommendedEpochs = "recommended_epochs"
        case recommendedBatchSize = "recommended_batch_size"
        case recommendedXPBDBackend = "recommended_xpbd_backend"
        case workerThreads = "worker_threads"
        case coreMLComputeUnits = "coreml_compute_units"
        case aneTraining = "ane_training"
        case torchAvailable = "torch_available"
        case torchMPSAvailable = "torch_mps_available"
        case coreMLToolsAvailable = "coremltools_available"
        case environment
        case notes
    }
}

public struct ClothCatalogSnapshot: Sendable {
    public var eligible: [GarmentRecord]
    public var ineligible: [GarmentRecord]
    public var cookedWeights: [CookedWeightRecord]
    public var garmentRootExists: Bool
    public var weightsRootExists: Bool
}

public enum ClothCatalogScanner {
    public static func scan(repoRoot: URL, fileManager: FileManager = .default) -> ClothCatalogSnapshot {
        let garmentRoot = repoRoot.appendingPathComponent("assets/garments", isDirectory: true)
        let weightsRoot = repoRoot.appendingPathComponent("assets/neural_cloth_weights", isDirectory: true)
        return scan(garmentRoot: garmentRoot, weightsRoot: weightsRoot, fileManager: fileManager)
    }

    public static func scan(
        garmentRoot: URL,
        weightsRoot: URL,
        fileManager: FileManager = .default
    ) -> ClothCatalogSnapshot {
        let cooked = scanCookedWeights(root: weightsRoot, fileManager: fileManager)
        var eligible: [GarmentRecord] = []
        var ineligible: [GarmentRecord] = []

        var isDirectory = ObjCBool(false)
        guard fileManager.fileExists(atPath: garmentRoot.path, isDirectory: &isDirectory),
              isDirectory.boolValue,
              let enumerator = fileManager.enumerator(
                at: garmentRoot,
                includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
              ) else {
            return ClothCatalogSnapshot(
                eligible: [],
                ineligible: [],
                cookedWeights: cooked,
                garmentRootExists: false,
                weightsRootExists: fileManager.fileExists(atPath: weightsRoot.path)
            )
        }

        let cookedByGarment = Dictionary(grouping: cooked, by: \.garmentID)
        for case let url as URL in enumerator {
            guard url.pathExtension == "garment" else { continue }
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            let record = makeGarmentRecord(
                url: url,
                cookedWeights: cookedByGarment[id(from: url)] ?? [],
                modifiedAt: values?.contentModificationDate
            )
            if record.isEligible {
                eligible.append(record)
            } else {
                ineligible.append(record)
            }
        }

        return ClothCatalogSnapshot(
            eligible: eligible.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending },
            ineligible: ineligible.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending },
            cookedWeights: cooked,
            garmentRootExists: true,
            weightsRootExists: fileManager.fileExists(atPath: weightsRoot.path)
        )
    }

    public static func scanCookedWeights(root: URL, fileManager: FileManager = .default) -> [CookedWeightRecord] {
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var records: [CookedWeightRecord] = []
        for case let url as URL in enumerator {
            let ext = url.pathExtension
            guard ext == "cloth_weights" || ext == "mlpackage" else { continue }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let garmentID = url.deletingLastPathComponent().lastPathComponent
            records.append(CookedWeightRecord(
                id: url.path,
                garmentID: garmentID,
                url: url,
                kind: ext,
                sizeBytes: Int64(values?.fileSize ?? 0),
                modifiedAt: values?.contentModificationDate,
                hash: fileManager.fileExists(atPath: url.path) && ext != "mlpackage" ? fileHash(url: url) : nil
            ))
        }
        return records.sorted { $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending }
    }

    private static func makeGarmentRecord(
        url: URL,
        cookedWeights: [CookedWeightRecord],
        modifiedAt: Date?
    ) -> GarmentRecord {
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let explicitEligible = parseClothSimulatedFlag(text)
        let isEligible = explicitEligible ?? true
        let recordID = id(from: url)
        let currentHash = fileHash(url: url) ?? "missing"
        let newestCooked = cookedWeights.compactMap(\.modifiedAt).max()
        let hasWeights = cookedWeights.contains { $0.kind == "cloth_weights" || $0.kind == "mlpackage" }
        let trainingState: GarmentRecord.TrainingState
        if !hasWeights {
            trainingState = .missing
        } else if let modifiedAt, let newestCooked, modifiedAt > newestCooked {
            trainingState = .stale
        } else {
            trainingState = .trained
        }
        return GarmentRecord(
            id: recordID,
            displayName: displayName(from: recordID, text: text),
            url: url,
            sourceHash: currentHash,
            vertexCount: parseVertexCount(text),
            isEligible: isEligible,
            ineligibilityReason: isEligible ? nil : "Plain rigged outfit piece; use LBS plus secondary-motion springs rather than PBNS cloth.",
            trainingState: trainingState,
            lastTrained: newestCooked,
            cookedDirectory: cookedWeights.first?.url.deletingLastPathComponent()
        )
    }

    private static func id(from url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }

    private static func displayName(from id: String, text: String) -> String {
        if let name = firstCapture(in: text, patterns: [
            #""display_name"\s*:\s*"([^"]+)""#,
            #""name"\s*:\s*"([^"]+)""#,
            #"display_name\s*=\s*"([^"]+)""#,
            #"name\s*=\s*"([^"]+)""#,
        ]) {
            return name
        }
        return id
            .split(separator: "_")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }

    private static func parseVertexCount(_ text: String) -> Int {
        if let capture = firstCapture(in: text, patterns: [
            #""vertex_count"\s*:\s*([0-9]+)"#,
            #"vertex_count\s*=\s*([0-9]+)"#,
            #"vertices\s*=\s*([0-9]+)"#,
        ]) {
            return Int(capture) ?? 0
        }
        return text.split(whereSeparator: \.isNewline).filter { line in
            line.trimmingCharacters(in: .whitespaces).hasPrefix("v ")
        }.count
    }

    private static func parseClothSimulatedFlag(_ text: String) -> Bool? {
        guard let capture = firstCapture(in: text, patterns: [
            #""cloth_simulated"\s*:\s*(true|false)"#,
            #"cloth_simulated\s*=\s*(true|false)"#,
            #"cloth_simulated\s+(true|false)"#,
        ], options: [.caseInsensitive]) else {
            return nil
        }
        return capture.lowercased() == "true"
    }

    private static func firstCapture(in text: String, patterns: [String]) -> String? {
        firstCapture(in: text, patterns: patterns, options: [])
    }

    private static func firstCapture(
        in text: String,
        patterns: [String],
        options: NSRegularExpression.Options
    ) -> String? {
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { continue }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            guard let match = regex.firstMatch(in: text, range: range),
                  match.numberOfRanges > 1,
                  let captureRange = Range(match.range(at: 1), in: text) else { continue }
            return String(text[captureRange])
        }
        return nil
    }

    private static func fileHash(url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

public struct ClothTrainingEvent: Codable, Hashable, Identifiable, Sendable {
    public static let currentSchema = "cloth_train.event.v1"

    public var id = UUID()
    public var schema: String
    public var kind: String
    public var phase: String?
    public var total: Int?
    public var current: Int?
    public var totalEpochs: Int?
    public var epoch: Int?
    public var wallMs: Double?
    public var wallMsPerSample: Double?
    public var lossRecon: Double?
    public var lossStrain: Double?
    public var lossBend: Double?
    public var lossCollision: Double?
    public var lossTotal: Double?
    public var objPath: String?
    public var mlpackagePath: String?
    public var clothWeightsPath: String?
    public var weightsHash: String?
    public var exitCode: Int?

    enum CodingKeys: String, CodingKey {
        case schema, kind, phase, total, current, epoch
        case totalEpochs = "total_epochs"
        case wallMs = "wall_ms"
        case wallMsPerSample = "wall_ms_per_sample"
        case lossRecon = "loss_recon"
        case lossStrain = "loss_strain"
        case lossBend = "loss_bend"
        case lossCollision = "loss_collision"
        case lossTotal = "loss_total"
        case objPath = "obj_path"
        case mlpackagePath = "mlpackage_path"
        case clothWeightsPath = "cloth_weights_path"
        case weightsHash = "weights_hash"
        case exitCode = "exit_code"
    }

    public init(
        schema: String = Self.currentSchema,
        kind: String,
        phase: String? = nil,
        total: Int? = nil,
        current: Int? = nil,
        totalEpochs: Int? = nil,
        epoch: Int? = nil,
        lossTotal: Double? = nil
    ) {
        self.schema = schema
        self.kind = kind
        self.phase = phase
        self.total = total
        self.current = current
        self.totalEpochs = totalEpochs
        self.epoch = epoch
        self.lossTotal = lossTotal
    }
}

public struct LossPoint: Identifiable, Hashable, Sendable {
    public var id: Int { epoch }
    public var epoch: Int
    public var recon: Double
    public var strain: Double
    public var bend: Double
    public var collision: Double
    public var total: Double
}

public struct TrainingEventLineDecoder: Sendable {
    private var buffer = ""
    private let decoder = JSONDecoder()

    public init() {}

    public mutating func ingest(_ chunk: String) -> [ClothTrainingEvent] {
        buffer.append(chunk)
        var events: [ClothTrainingEvent] = []
        while let newline = buffer.firstIndex(where: \.isNewline) {
            let line = String(buffer[..<newline]).trimmingCharacters(in: .whitespacesAndNewlines)
            buffer.removeSubrange(...newline)
            guard !line.isEmpty, let data = line.data(using: .utf8) else { continue }
            guard let event = try? decoder.decode(ClothTrainingEvent.self, from: data),
                  event.schema == ClothTrainingEvent.currentSchema else { continue }
            events.append(event)
        }
        return events
    }
}

@MainActor
public final class ClothTrainerStore: ObservableObject {
    @Published public private(set) var garments: [GarmentRecord] = []
    @Published public private(set) var ineligibleGarments: [GarmentRecord] = []
    @Published public private(set) var cookedWeights: [CookedWeightRecord] = []
    @Published public var selectedGarmentID: GarmentRecord.ID?
    @Published public var selectedTab: ClothTrainerTab = .viewport
    @Published public var selectedPreset: ClothTrainingPreset = .default
    @Published public var config = ClothTrainingConfig()
    @Published public private(set) var capability: ToolCapability = .disabled(reason: "Not checked")
    @Published public private(set) var runState: ToolRunState = .idle
    @Published public private(set) var currentPhase = "Idle"
    @Published public private(set) var sampleProgress: (current: Int, total: Int) = (0, 0)
    @Published public private(set) var epochProgress: (current: Int, total: Int) = (0, 0)
    @Published public private(set) var lossPoints: [LossPoint] = []
    @Published public private(set) var latestIntermediateOBJ: String?
    @Published public private(set) var latestWeightsHash: String?
    @Published public private(set) var lastError: String?
    @Published public private(set) var workerStatus = ""
    @Published public var liveLog = LiveLog(maxCharacters: 256_000)
    @Published public var includeIneligible = true
    @Published public private(set) var catalogQueue: [ClothTrainingQueueItem] = []
    @Published public private(set) var queueSummary: ClothTrainingQueueSummary?
    @Published public var comparePose = "shoulder_twist_45deg"
    @Published public var selectedCompareLeftID: CookedWeightRecord.ID?
    @Published public var selectedCompareRightID: CookedWeightRecord.ID?
    @Published public private(set) var comparisonReport: ClothComparisonReport?
    @Published public private(set) var parityReport: ClothParityReport?
    @Published public private(set) var catalogManifest: ClothCatalogManifestReport?
    @Published public private(set) var appleSiliconProfile: ClothAppleSiliconProfile?
    @Published public var paritySampleCount = 8
    @Published public var parityToleranceMeters = 0.002
    @Published public private(set) var environmentReport = ""
    @Published public private(set) var coreMLAvailable: Bool?

    public let repoRoot: URL
    private let libraryRootOverride: URL?
    private let monitor = ProcessOutputMonitor()
    private var eventDecoder = TrainingEventLineDecoder()
    private let reportDecoder = JSONDecoder()
    private var startedAt: Date?
    private var cancelRequested = false
    private var activeCommand: ToolCommand = ClothTrainerCommands.workerModuleCommand
    private var queueStartedAt: Date?
    private var queueRunning = false
    private var activeQueueItemID: ClothTrainingQueueItem.ID?
    private let maxLossPoints = 2_048
    private var structuredReportBuffer = ""

    public init(repoRoot: URL? = nil, libraryRoot: URL? = nil) {
        self.repoRoot = repoRoot ?? RepoRootDiscovery.locateRoot() ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        self.libraryRootOverride = libraryRoot ?? repoRoot
        refresh()
    }

    public var selectedGarment: GarmentRecord? {
        guard let selectedGarmentID else { return garments.first }
        return garments.first { $0.id == selectedGarmentID }
    }

    public var selectedNativeWeight: CookedWeightRecord? {
        let nativeWeights = cookedWeights.filter { $0.kind == "cloth_weights" }
        if let selectedID = selectedGarmentID,
           let matchingWeight = nativeWeights.first(where: { $0.garmentID == selectedID }) {
            return matchingWeight
        }
        return nativeWeights.first
    }

    public var nativeWeights: [CookedWeightRecord] {
        cookedWeights.filter { $0.kind == "cloth_weights" }
    }

    public var selectedCompareLeft: CookedWeightRecord? {
        guard let selectedCompareLeftID else { return nativeWeights.first }
        return nativeWeights.first { $0.id == selectedCompareLeftID }
    }

    public var selectedCompareRight: CookedWeightRecord? {
        guard let selectedCompareRightID else {
            return nativeWeights.dropFirst().first ?? nativeWeights.first
        }
        return nativeWeights.first { $0.id == selectedCompareRightID }
    }

    public var queueProgress: (completed: Int, total: Int) {
        let completed = catalogQueue.filter { item in
            item.state == .succeeded || item.state == .failed || item.state == .cancelled
        }.count
        return (completed, catalogQueue.count)
    }

    public var workerDirectory: URL {
        repoRoot.appendingPathComponent("tools/cloth_train", isDirectory: true)
    }

    public var appSupportDirectory: URL {
        if let libraryRootOverride {
            return libraryRootOverride
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base.appendingPathComponent("Neural Cloth Trainer", isDirectory: true)
    }

    public var importedGarmentDirectory: URL {
        if let libraryRootOverride {
            return libraryRootOverride.appendingPathComponent("assets/garments", isDirectory: true)
        }
        return appSupportDirectory.appendingPathComponent("Imported Garments", isDirectory: true)
    }

    public var outputDirectory: URL {
        if let libraryRootOverride {
            return libraryRootOverride.appendingPathComponent("assets/neural_cloth_weights", isDirectory: true)
        }
        return appSupportDirectory.appendingPathComponent("Neural Cloth Weights", isDirectory: true)
    }

    public var catalogManifestURL: URL {
        outputDirectory.appendingPathComponent("manifest.json")
    }

    public var hasWorker: Bool {
        FileManager.default.fileExists(atPath: workerDirectory.path)
    }

    public func refresh() {
        let snapshot = ClothCatalogScanner.scan(garmentRoot: importedGarmentDirectory, weightsRoot: outputDirectory)
        garments = snapshot.eligible
        ineligibleGarments = snapshot.ineligible
        cookedWeights = snapshot.cookedWeights
        loadCatalogManifest()
        if selectedGarmentID == nil || !garments.contains(where: { $0.id == selectedGarmentID }) {
            selectedGarmentID = garments.first?.id
        }
        reconcileWeightSelection()
        refreshCapability()
    }

    public func importGarments() {
        let panel = NSOpenPanel()
        panel.title = "Import Garments"
        panel.prompt = "Import"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [UTType(filenameExtension: "garment") ?? .data]

        guard panel.runModal() == .OK else { return }
        importGarments(from: panel.urls)
    }

    public func importGarments(from urls: [URL], fileManager: FileManager = .default) {
        guard !urls.isEmpty else { return }
        do {
            try fileManager.createDirectory(at: importedGarmentDirectory, withIntermediateDirectories: true)
            var lastImportedID: GarmentRecord.ID?
            for sourceURL in urls where sourceURL.pathExtension == "garment" {
                let destination = uniqueImportDestination(for: sourceURL, fileManager: fileManager)
                if fileManager.fileExists(atPath: destination.path) {
                    try fileManager.removeItem(at: destination)
                }
                try fileManager.copyItem(at: sourceURL, to: destination)
                lastImportedID = destination.deletingPathExtension().lastPathComponent
            }
            refresh()
            if let lastImportedID {
                selectedGarmentID = lastImportedID
            }
        } catch {
            lastError = "Could not import garment: \(error.localizedDescription)"
        }
    }

    private func uniqueImportDestination(for sourceURL: URL, fileManager: FileManager) -> URL {
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitizedName = Self.sanitizedFileStem(baseName.isEmpty ? "garment" : baseName)
        var destination = importedGarmentDirectory
            .appendingPathComponent(sanitizedName)
            .appendingPathExtension("garment")
        var suffix = 2
        while fileManager.fileExists(atPath: destination.path) {
            destination = importedGarmentDirectory
                .appendingPathComponent("\(sanitizedName)-\(suffix)")
                .appendingPathExtension("garment")
            suffix += 1
        }
        return destination
    }

    private static func sanitizedFileStem(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let scalars = raw.unicodeScalars.map { scalar in
            allowed.contains(scalar) ? Character(scalar) : "-"
        }
        let collapsed = String(scalars)
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
        return collapsed.isEmpty ? "garment" : collapsed
    }

    public func applyPreset(_ preset: ClothTrainingPreset) {
        selectedPreset = preset
        if let presetConfig = preset.config {
            config = presetConfig
        }
    }

    private func reconcileWeightSelection() {
        let weights = nativeWeights
        if selectedCompareLeftID == nil || !weights.contains(where: { $0.id == selectedCompareLeftID }) {
            selectedCompareLeftID = weights.first?.id
        }
        if selectedCompareRightID == nil || !weights.contains(where: { $0.id == selectedCompareRightID }) {
            selectedCompareRightID = weights.dropFirst().first?.id ?? weights.first?.id
        }
        if selectedCompareLeftID == selectedCompareRightID, weights.count > 1 {
            selectedCompareRightID = weights.first { $0.id != selectedCompareLeftID }?.id
        }
    }

    public func refreshCapability() {
        if !hasWorker {
            capability = .missingArtifact(
                path: "tools/cloth_train",
                hint: "Install or configure the local Python cloth worker before training. Expected path: tools/cloth_train."
            )
            workerStatus = capability.detail
            return
        }
        guard locatePython() != nil else {
            capability = .missingExecutable(
                candidates: ["tools/cloth_train/.venv/bin/python3", ".venv/evo_motion_py311/bin/python", "/opt/homebrew/bin/python3", "/usr/local/bin/python3", "/usr/bin/python3"],
                buildHint: "Install Python 3.11+; PyTorch MPS and coremltools unlock the full Apple Silicon M1-M5 path."
            )
            workerStatus = capability.detail
            return
        }
        capability = .available(executablePath: "Local cloth worker ready")
        workerStatus = "Apple Silicon worker found; PyTorch MPS, Metal XPBD, Accelerate/NEON, and CoreML export lanes are probed inside the trainer."
    }

    public func startTraining(
        garment garmentOverride: GarmentRecord? = nil,
        queueItemID: ClothTrainingQueueItem.ID? = nil
    ) {
        guard !runState.isRunning else {
            cancelTraining()
            return
        }
        guard let garment = garmentOverride ?? selectedGarment else {
            lastError = "Select a cloth-simulated garment before training."
            return
        }
        refreshCapability()
        guard hasWorker else {
            failBeforeLaunch(ClothTrainerCommands.workerModuleCommand, reason: capability.detail)
            return
        }
        guard let python = locatePython() else {
            failBeforeLaunch(ClothTrainerCommands.workerModuleCommand, reason: capability.detail)
            return
        }

        let command = ClothTrainerCommands.workerModuleCommand
        activeCommand = command
        activeQueueItemID = queueItemID
        if let queueItemID, let itemIndex = catalogQueue.firstIndex(where: { $0.id == queueItemID }) {
            catalogQueue[itemIndex].state = .running
            catalogQueue[itemIndex].startedAt = Date()
            catalogQueue[itemIndex].message = "Training"
        } else {
            queueRunning = false
        }
        let output = outputDirectory.appendingPathComponent(garment.id, isDirectory: true)
        eventDecoder = TrainingEventLineDecoder()
        structuredReportBuffer = ""
        cancelRequested = false
        startedAt = Date()
        currentPhase = "Launching worker"
        sampleProgress = (0, config.sampleCount)
        epochProgress = (0, config.epochCount)
        lossPoints.removeAll()
        latestIntermediateOBJ = nil
        latestWeightsHash = nil
        lastError = nil
        liveLog.clear()

        let arguments = config.launchArguments(garment: garment, outputDirectory: output)
        let workerArguments = config.workerArguments(garment: garment, outputDirectory: output)
        liveLog.append("Running Cloth Trainer\n")
        liveLog.append("\(ClothTrainingConfig.shellQuote(python.path)) -c <inline MPS-safe cloth_train launcher> \(workerArguments.map(ClothTrainingConfig.shellQuote).joined(separator: " "))\n\n")
        runState = .running(commandID: command.id, label: command.label, startedAt: startedAt ?? Date())

        let environment = makeWorkerEnvironment()

        let request = ProcessOutputMonitor.RunRequest(
            executable: python,
            arguments: arguments,
            environment: environment,
            workingDirectory: repoRoot,
            callbackQueue: .main,
            lineHandler: { [weak self] text, _ in
                Task { @MainActor in self?.handleProcessText(text) }
            }
        )
        monitor.run(request) { [weak self] result in
            Task { @MainActor in self?.finish(command: command, result: result) }
        }
    }

    public func cancelTraining() {
        guard runState.isRunning else { return }
        cancelRequested = true
        queueRunning = false
        monitor.terminate()
        let command = activeCommand
        runState = .cancelled(
            commandID: command.id,
            label: command.label,
            durationSeconds: startedAt.map { Date().timeIntervalSince($0) },
            combinedLog: liveLog.text
        )
        currentPhase = "Cancelled"
        _ = completeActiveQueueItem(succeeded: false, cancelled: true, message: "Cancelled", duration: startedAt.map { Date().timeIntervalSince($0) })
    }

    public func copyCommandToPasteboard() {
        guard let garment = selectedGarment else { return }
        let output = outputDirectory.appendingPathComponent(garment.id, isDirectory: true)
        let command = config.shellCommand(
            garment: garment,
            outputDirectory: output,
            python: locatePython(),
            repoRoot: repoRoot
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    public func inspectionShellCommand(pose: String = "shoulder_twist_45deg") -> String? {
        guard let garment = selectedGarment,
              let weight = selectedNativeWeight else {
            return nil
        }
        let out = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("\(weight.garmentID)_\(pose).obj")
        let python = locatePython()?.path ?? "python3"
        let tokens = [
            "cd",
            ClothTrainingConfig.shellQuote(repoRoot.path),
            "&&",
            "PYTHONPATH=tools/cloth_train",
            ClothTrainingConfig.shellQuote(python),
            "-m",
            "cloth_train.cli",
            "--inspect",
            "--weights",
            ClothTrainingConfig.shellQuote(weight.url.path),
            "--garment",
            ClothTrainingConfig.shellQuote(garment.url.path),
            "--pose",
            ClothTrainingConfig.shellQuote(pose),
            "--out",
            ClothTrainingConfig.shellQuote(out.path),
        ]
        return tokens.joined(separator: " ")
    }

    public func copyInspectionCommandToPasteboard() {
        guard let command = inspectionShellCommand() else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    public func compareShellCommand(
        left: CookedWeightRecord,
        right: CookedWeightRecord,
        garment: GarmentRecord,
        pose: String,
        outDirectory: URL,
        python: URL? = nil,
        repoRoot: URL? = nil
    ) -> String {
        let workerArgs = [
            "--compare",
            "--left", left.url.path,
            "--right", right.url.path,
            "--garment", garment.url.path,
            "--pose", pose,
            "--out-dir", outDirectory.path,
        ]
        return workerShellCommand(workerArguments: workerArgs, python: python, repoRoot: repoRoot)
    }

    public func currentCompareShellCommand() -> String? {
        guard let left = selectedCompareLeft,
              let right = selectedCompareRight,
              let garment = selectedGarment else {
            return nil
        }
        return compareShellCommand(
            left: left,
            right: right,
            garment: garment,
            pose: comparePose,
            outDirectory: temporaryReportDirectory(prefix: "evo_cloth_compare_\(garment.id)"),
            python: locatePython(),
            repoRoot: repoRoot
        )
    }

    public func copyCompareCommandToPasteboard() {
        guard let command = currentCompareShellCommand() else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    public func runComparison() {
        guard let left = selectedCompareLeft,
              let right = selectedCompareRight,
              let garment = selectedGarment else {
            lastError = "Select a garment and two native .cloth_weights files before comparing."
            return
        }
        comparisonReport = nil
        let outDirectory = temporaryReportDirectory(prefix: "evo_cloth_compare_\(garment.id)")
        let workerArgs = [
            "--compare",
            "--left", left.url.path,
            "--right", right.url.path,
            "--garment", garment.url.path,
            "--pose", comparePose,
            "--out-dir", outDirectory.path,
        ]
        runModuleCommand(
            command: ClothTrainerCommands.compareWeightsCommand,
            title: "Running Cloth Weight Compare",
            workerArguments: workerArgs
        )
    }

    public func runParityCheck() {
        guard let garment = selectedGarment else {
            lastError = "Select a garment before running the XPBD parity lab."
            return
        }
        parityReport = nil
        let outDirectory = temporaryReportDirectory(prefix: "evo_cloth_parity_\(garment.id)")
        let workerArgs = [
            "--parity-check",
            "--garment", garment.url.path,
            "--samples", "\(max(1, paritySampleCount))",
            "--seed", config.seed,
            "--tolerance", String(format: "%.8g", locale: Locale(identifier: "en_US_POSIX"), parityToleranceMeters),
            "--out-dir", outDirectory.path,
        ]
        runModuleCommand(
            command: ClothTrainerCommands.parityLabCommand,
            title: "Running XPBD Parity Lab",
            workerArguments: workerArgs
        )
    }

    public func runEnvironmentProbe() {
        environmentReport = ""
        coreMLAvailable = nil
        runModuleCommand(
            command: ClothTrainerCommands.environmentProbeCommand,
            title: "Checking Cloth Trainer Environment",
            workerArguments: ["--verify-environment"]
        )
    }

    public func runAppleSiliconProbe() {
        appleSiliconProfile = nil
        runModuleCommand(
            command: ClothTrainerCommands.appleSiliconProfileCommand,
            title: "Inspecting Apple Silicon Profile",
            workerArguments: [
                "--apple-silicon-profile",
                "--apple-silicon-tier", config.appleSiliconTier.rawValue,
                "--mps-memory", config.mpsMemoryMode.rawValue,
            ]
        )
    }

    public func applyAppleSiliconRecommendation() {
        guard let profile = appleSiliconProfile else { return }
        config.sampleCount = profile.recommendedSamples
        config.epochCount = profile.recommendedEpochs
        config.batchSize = profile.recommendedBatchSize
        config.backend = ClothTrainingConfig.Backend(rawValue: profile.recommendedXPBDBackend) ?? .auto
        config.appleSiliconTier = ClothTrainingConfig.AppleSiliconTier(rawValue: profile.chipTier) ?? .auto
        config.mpsMemoryMode = ClothTrainingConfig.MPSMemoryMode(rawValue: profile.mpsMemoryMode) ?? config.mpsMemoryMode
        selectedPreset = ClothTrainingPreset(rawValue: profile.recommendedPreset) ?? .custom
    }

    public func copyCoreMLInstallCommandToPasteboard() {
        let python = locatePython()?.path ?? "python3"
        let command = "\(ClothTrainingConfig.shellQuote(python)) -m pip install coremltools"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    public func runCatalogStatus() {
        catalogManifest = nil
        runModuleCommand(
            command: ClothTrainerCommands.catalogStatusCommand,
            title: "Refreshing Cloth Catalog Manifest",
            workerArguments: [
                "--catalog-status",
                "--catalog", "tools/cloth_train/catalog.tsv",
                "--manifest-out", catalogManifestURL.path,
            ]
        )
    }

    public func copyCatalogStatusCommandToPasteboard() {
        let command = workerShellCommand(
            workerArguments: [
                "--catalog-status",
                "--catalog", "tools/cloth_train/catalog.tsv",
                "--manifest-out", catalogManifestURL.path,
            ],
            python: locatePython(),
            repoRoot: repoRoot
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    public func prepareCatalogQueue(includeTrained: Bool = false) {
        refresh()
        queueRunning = false
        activeQueueItemID = nil
        queueStartedAt = nil
        queueSummary = nil
        catalogQueue = garments
            .filter { includeTrained || $0.trainingState != .trained }
            .map { garment in
                ClothTrainingQueueItem(
                    garmentID: garment.id,
                    displayName: garment.displayName,
                    sourceHash: garment.sourceHash,
                    trainingStateAtQueue: garment.trainingState,
                    samples: config.sampleCount,
                    epochs: config.epochCount,
                    backend: config.backend
                )
            }
    }

    public func startCatalogQueue(includeTrained: Bool = false) {
        if catalogQueue.isEmpty {
            prepareCatalogQueue(includeTrained: includeTrained)
        } else {
            catalogQueue = catalogQueue.map { item in
                var copy = item
                if copy.state == .failed || copy.state == .cancelled {
                    copy.state = .pending
                    copy.startedAt = nil
                    copy.finishedAt = nil
                    copy.message = nil
                    copy.latestLoss = nil
                }
                return copy
            }
        }
        guard catalogQueue.contains(where: { $0.state == .pending }) else { return }
        queueRunning = true
        queueStartedAt = Date()
        queueSummary = nil
        startNextQueuedItem()
    }

    public func retryFailedQueueItems() {
        guard !runState.isRunning else { return }
        catalogQueue = catalogQueue.map { item in
            var copy = item
            if copy.state == .failed || copy.state == .cancelled {
                copy.state = .pending
                copy.startedAt = nil
                copy.finishedAt = nil
                copy.message = nil
                copy.latestLoss = nil
            }
            return copy
        }
        queueRunning = true
        if queueStartedAt == nil { queueStartedAt = Date() }
        startNextQueuedItem()
    }

    public func stopCatalogQueue() {
        queueRunning = false
        if runState.isRunning {
            cancelTraining()
        }
        queueSummary = makeQueueSummary(duration: queueStartedAt.map { Date().timeIntervalSince($0) })
    }

    public func revealWeights() {
        let url = outputDirectory
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    public func openPrompt() {
        let url = repoRoot.appendingPathComponent("Cowork/IMPLEMENTATION_PROMPT_phase22_cloth_trainer_tool.md")
        NSWorkspace.shared.open(url)
    }

    public func ingest(event: ClothTrainingEvent) {
        switch event.kind {
        case "phase_start":
            currentPhase = event.phase.map(Self.displayPhase) ?? "Running"
            if event.phase == "sample_generation" {
                sampleProgress = (0, event.total ?? config.sampleCount)
            } else if event.phase == "training" {
                epochProgress = (0, event.totalEpochs ?? config.epochCount)
            }
        case "sample_progress":
            sampleProgress = (event.current ?? sampleProgress.current, event.total ?? sampleProgress.total)
        case "epoch_done":
            let point = LossPoint(
                epoch: event.epoch ?? (lossPoints.last?.epoch ?? 0) + 1,
                recon: event.lossRecon ?? 0,
                strain: event.lossStrain ?? 0,
                bend: event.lossBend ?? 0,
                collision: event.lossCollision ?? 0,
                total: event.lossTotal ?? 0
            )
            appendLossPoint(point)
            if let activeQueueItemID,
               let itemIndex = catalogQueue.firstIndex(where: { $0.id == activeQueueItemID }) {
                catalogQueue[itemIndex].latestLoss = point.total
                catalogQueue[itemIndex].message = "epoch \(point.epoch)/\(max(epochProgress.total, event.totalEpochs ?? config.epochCount))"
            }
            epochProgress = (point.epoch, max(epochProgress.total, point.epoch))
            currentPhase = "Training network"
        case "intermediate_export":
            latestIntermediateOBJ = event.objPath
        case "phase_done":
            if event.phase == "coreml_export" {
                latestWeightsHash = event.weightsHash
                if let path = event.clothWeightsPath ?? event.mlpackagePath {
                    liveLog.append("Exported \(path)\n")
                }
            }
        case "run_done":
            currentPhase = event.exitCode == 0 ? "Done" : "Failed"
        default:
            break
        }
    }

    func handleProcessText(_ text: String) {
        liveLog.append(text)
        parseStructuredReports(from: text)
        if text.contains("cloth_train environment:") || text.contains("coremltools") || text.contains("evo_cloth_xpbd_runner") {
            environmentReport.append(text)
        }
        for event in eventDecoder.ingest(text) {
            ingest(event: event)
        }
    }

    private func finish(command: ToolCommand, result: Result<ProcessOutputMonitor.RunResult, Error>) {
        var shouldContinueQueue = false
        parseStructuredReports(from: "", flush: true)
        defer {
            cancelRequested = false
            refresh()
            if shouldContinueQueue {
                Task { @MainActor [weak self] in self?.startNextQueuedItem() }
            }
        }
        switch result {
        case .success(let run):
            if cancelRequested {
                _ = completeActiveQueueItem(succeeded: false, cancelled: true, message: "Cancelled", duration: run.durationSeconds)
                runState = .cancelled(
                    commandID: command.id,
                    label: command.label,
                    durationSeconds: run.durationSeconds,
                    combinedLog: run.combinedLog
                )
                currentPhase = "Cancelled"
            } else if run.succeeded {
                shouldContinueQueue = completeActiveQueueItem(succeeded: true, cancelled: false, message: "Done", duration: run.durationSeconds)
                runState = .succeeded(
                    commandID: command.id,
                    label: command.label,
                    exitCode: run.exitCode,
                    durationSeconds: run.durationSeconds,
                    combinedLog: run.combinedLog
                )
                currentPhase = "Done"
            } else {
                let reason = "Worker exited with code \(run.exitCode)."
                shouldContinueQueue = completeActiveQueueItem(succeeded: false, cancelled: false, message: reason, duration: run.durationSeconds)
                lastError = reason
                runState = .failed(
                    commandID: command.id,
                    label: command.label,
                    exitCode: run.exitCode,
                    durationSeconds: run.durationSeconds,
                    combinedLog: run.combinedLog,
                    reason: reason
                )
                currentPhase = "Failed"
            }
        case .failure(let error):
            lastError = error.localizedDescription
            shouldContinueQueue = completeActiveQueueItem(succeeded: false, cancelled: false, message: error.localizedDescription, duration: startedAt.map { Date().timeIntervalSince($0) })
            runState = .failed(
                commandID: command.id,
                label: command.label,
                exitCode: nil,
                durationSeconds: startedAt.map { Date().timeIntervalSince($0) },
                combinedLog: liveLog.text,
                reason: error.localizedDescription
            )
            currentPhase = "Failed"
        }
    }

    private func failBeforeLaunch(_ command: ToolCommand, reason: String) {
        liveLog.clear()
        liveLog.append("Cloth Trainer backend unavailable.\n\(reason)\n")
        lastError = reason
        currentPhase = "Worker missing"
        runState = .failed(
            commandID: command.id,
            label: command.label,
            exitCode: nil,
            durationSeconds: nil,
            combinedLog: liveLog.text,
            reason: reason
        )
    }

    private func runModuleCommand(
        command: ToolCommand,
        title: String,
        workerArguments: [String]
    ) {
        guard !runState.isRunning else {
            cancelTraining()
            return
        }
        refreshCapability()
        guard hasWorker else {
            failBeforeLaunch(command, reason: capability.detail)
            return
        }
        guard let python = locatePython() else {
            failBeforeLaunch(command, reason: capability.detail)
            return
        }

        activeCommand = command
        activeQueueItemID = nil
        eventDecoder = TrainingEventLineDecoder()
        structuredReportBuffer = ""
        cancelRequested = false
        startedAt = Date()
        currentPhase = title
        lastError = nil
        liveLog.clear()
        liveLog.append("\(title)\n")
        liveLog.append(workerShellCommand(workerArguments: workerArguments, python: python, repoRoot: repoRoot))
        liveLog.append("\n\n")
        runState = .running(commandID: command.id, label: command.label, startedAt: startedAt ?? Date())

        let request = ProcessOutputMonitor.RunRequest(
            executable: python,
            arguments: ["-m", "cloth_train.cli"] + workerArguments,
            environment: makeWorkerEnvironment(),
            workingDirectory: repoRoot,
            callbackQueue: .main,
            lineHandler: { [weak self] text, _ in
                Task { @MainActor in self?.handleProcessText(text) }
            }
        )
        monitor.run(request) { [weak self] result in
            Task { @MainActor in self?.finish(command: command, result: result) }
        }
    }

    private func makeWorkerEnvironment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        environment["PYTHONPATH"] = "tools/cloth_train"
        environment["PYTHONUNBUFFERED"] = "1"
        environment["PYTORCH_ENABLE_MPS_FALLBACK"] = "1"
        environment["PYTORCH_MPS_PREFER_METAL"] = "1"
        environment["PYTORCH_MPS_FAST_MATH"] = "0"
        environment["PYTORCH_MPS_HIGH_WATERMARK_RATIO"] = config.mpsMemoryMode.highWatermark
        environment["PYTORCH_MPS_LOW_WATERMARK_RATIO"] = config.mpsMemoryMode.lowWatermark
        environment["ACCELERATE_NEW_LAPACK"] = "1"
        environment["EVO_CLOTH_APPLE_SILICON_ONLY"] = "1"
        let workerThreads = "\(Self.recommendedWorkerThreads())"
        environment["EVO_CLOTH_WORKER_THREADS"] = workerThreads
        environment["OMP_NUM_THREADS"] = workerThreads
        environment["VECLIB_MAXIMUM_THREADS"] = workerThreads
        environment["EVO_CLOTH_XPBD_RUNNER"] = repoRoot
            .appendingPathComponent("build/apple-silicon-metal/debug/tools/evo_cloth_xpbd_runner/evo_cloth_xpbd_runner")
            .path
        return environment
    }

    private static func recommendedWorkerThreads() -> Int {
        let active = max(1, ProcessInfo.processInfo.activeProcessorCount)
        let performance = sysctlInt("hw.perflevel0.logicalcpu")
            ?? sysctlInt("hw.perflevel0.physicalcpu")
            ?? max(1, active - 2)
        return max(1, min(performance, active))
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        let status = name.withCString { cname in
            sysctlbyname(cname, &value, &size, nil, 0)
        }
        guard status == 0 else { return nil }
        return Int(value)
    }

    private func workerShellCommand(
        workerArguments: [String],
        python: URL? = nil,
        repoRoot: URL? = nil
    ) -> String {
        var tokens: [String] = []
        if let repoRoot {
            tokens.append("cd")
            tokens.append(ClothTrainingConfig.shellQuote(repoRoot.path))
            tokens.append("&&")
        }
        tokens.append("PYTHONPATH=tools/cloth_train")
        tokens.append(ClothTrainingConfig.shellQuote(python?.path ?? "python3"))
        tokens.append("-m")
        tokens.append("cloth_train.cli")
        tokens.append(contentsOf: workerArguments.map(ClothTrainingConfig.shellQuote))
        return tokens.joined(separator: " ")
    }

    private func temporaryReportDirectory(prefix: String) -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(prefix, isDirectory: true)
    }

    private func parseStructuredReports(from text: String, flush: Bool = false) {
        structuredReportBuffer.append(text)
        while let newline = structuredReportBuffer.firstIndex(where: \.isNewline) {
            let line = String(structuredReportBuffer[..<newline])
            structuredReportBuffer.removeSubrange(...newline)
            parseStructuredReportLine(line)
        }
        if flush {
            let line = structuredReportBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            structuredReportBuffer.removeAll(keepingCapacity: true)
            if !line.isEmpty {
                parseStructuredReportLine(line)
            }
        }
    }

    private func parseStructuredReportLine(_ rawLine: String) {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty, let data = line.data(using: .utf8) else { return }
        if line.contains(ClothComparisonReport.schema),
           let report = try? reportDecoder.decode(ClothComparisonReport.self, from: data),
           report.schema == ClothComparisonReport.schema {
            comparisonReport = report
        } else if line.contains(ClothParityReport.schema),
                  let report = try? reportDecoder.decode(ClothParityReport.self, from: data),
                  report.schema == ClothParityReport.schema {
            parityReport = report
        } else if line.contains(ClothCatalogManifestReport.schema),
                  let report = try? reportDecoder.decode(ClothCatalogManifestReport.self, from: data),
                  report.schema == ClothCatalogManifestReport.schema {
            catalogManifest = report
            if let profile = report.appleSilicon {
                appleSiliconProfile = profile
            }
        } else if line.contains(ClothAppleSiliconProfile.schema),
                  let report = try? reportDecoder.decode(ClothAppleSiliconProfile.self, from: data),
                  report.schema == ClothAppleSiliconProfile.schema {
            appleSiliconProfile = report
        }
        if line.contains("coremltools       : available") {
            coreMLAvailable = true
        } else if line.contains("coremltools       : absent") {
            coreMLAvailable = false
        }
    }

    private func appendLossPoint(_ point: LossPoint) {
        lossPoints.append(point)
        guard lossPoints.count > maxLossPoints else { return }
        var compacted: [LossPoint] = []
        compacted.reserveCapacity(maxLossPoints)
        for (index, point) in lossPoints.enumerated()
            where index.isMultiple(of: 2) || index == lossPoints.count - 1 {
            compacted.append(point)
        }
        if compacted.count > maxLossPoints {
            compacted = Array(compacted.suffix(maxLossPoints))
        }
        lossPoints = compacted
    }

    private func loadCatalogManifest() {
        guard FileManager.default.fileExists(atPath: catalogManifestURL.path),
              let data = try? Data(contentsOf: catalogManifestURL),
              let report = try? reportDecoder.decode(ClothCatalogManifestReport.self, from: data),
              report.schema == ClothCatalogManifestReport.schema else {
            catalogManifest = nil
            return
        }
        catalogManifest = report
        if let profile = report.appleSilicon {
            appleSiliconProfile = profile
        }
    }

    private func startNextQueuedItem() {
        guard queueRunning, !runState.isRunning else { return }
        guard let nextIndex = catalogQueue.firstIndex(where: { $0.state == .pending }) else {
            queueRunning = false
            activeQueueItemID = nil
            queueSummary = makeQueueSummary(duration: queueStartedAt.map { Date().timeIntervalSince($0) })
            return
        }
        let item = catalogQueue[nextIndex]
        guard let garment = garments.first(where: { $0.id == item.garmentID }) else {
            catalogQueue[nextIndex].state = .failed
            catalogQueue[nextIndex].finishedAt = Date()
            catalogQueue[nextIndex].message = "Garment missing"
            Task { @MainActor [weak self] in self?.startNextQueuedItem() }
            return
        }
        config.sampleCount = item.samples
        config.epochCount = item.epochs
        config.backend = item.backend
        selectedGarmentID = garment.id
        startTraining(garment: garment, queueItemID: item.id)
    }

    private func completeActiveQueueItem(
        succeeded: Bool,
        cancelled: Bool,
        message: String?,
        duration: TimeInterval?
    ) -> Bool {
        guard let activeQueueItemID,
              let itemIndex = catalogQueue.firstIndex(where: { $0.id == activeQueueItemID }) else {
            return false
        }
        catalogQueue[itemIndex].state = cancelled ? .cancelled : (succeeded ? .succeeded : .failed)
        catalogQueue[itemIndex].finishedAt = Date()
        catalogQueue[itemIndex].message = message
        self.activeQueueItemID = nil
        if cancelled || !succeeded {
            queueRunning = false
        }
        if !queueRunning || !catalogQueue.contains(where: { $0.state == .pending }) {
            queueSummary = makeQueueSummary(duration: queueStartedAt.map { Date().timeIntervalSince($0) } ?? duration)
            queueRunning = false
        }
        return queueRunning && catalogQueue.contains(where: { $0.state == .pending })
    }

    private func makeQueueSummary(duration: TimeInterval?) -> ClothTrainingQueueSummary {
        ClothTrainingQueueSummary(
            total: catalogQueue.count,
            succeeded: catalogQueue.filter { $0.state == .succeeded }.count,
            failed: catalogQueue.filter { $0.state == .failed }.count,
            cancelled: catalogQueue.filter { $0.state == .cancelled }.count,
            durationSeconds: duration
        )
    }

    private func locatePython() -> URL? {
        [
            repoRoot.appendingPathComponent("tools/cloth_train/.venv/bin/python3").path,
            repoRoot.appendingPathComponent(".venv/evo_motion_py311/bin/python").path,
            "/opt/homebrew/bin/python3",
            "/usr/local/bin/python3",
            "/usr/bin/python3",
        ]
            .map { URL(fileURLWithPath: $0) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private static func displayPhase(_ raw: String) -> String {
        switch raw {
        case "sample_generation": return "Generating XPBD samples"
        case "training": return "Training network"
        case "coreml_export": return "Exporting CoreML"
        default: return raw.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
}

@MainActor
struct ClothTrainerToolView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        ToolWindow(metadata: ClothTrainerKit.metadata) {
            HStack(spacing: 6) {
                ToolStatusBar(capability: store.capability, runState: store.runState, compact: true)
                StatusChip("\(store.garments.count) eligible", state: store.garments.isEmpty ? .warning : .success, symbolName: "tshirt")
                if !store.cookedWeights.isEmpty {
                    StatusChip("\(store.cookedWeights.count) cooked", state: .info, symbolName: "shippingbox")
                }
                Divider().frame(height: 16)
                Button { store.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .controlSize(.small)
                    .help("Refresh garments and cooked weights")
                Button { store.importGarments() } label: { Image(systemName: "square.and.arrow.down") }
                    .controlSize(.small)
                    .help("Import garment files")
                Button { store.copyCommandToPasteboard() } label: { Image(systemName: "doc.on.doc") }
                    .controlSize(.small)
                    .disabled(store.selectedGarment == nil)
                    .help("Copy the training command")
                Button { store.runState.isRunning ? store.cancelTraining() : store.startTraining() } label: {
                    Image(systemName: store.runState.isRunning ? "stop.fill" : "play.fill")
                }
                .controlSize(.small)
                .help(store.runState.isRunning ? "Cancel training" : "Start training")
                .disabled(!store.runState.isRunning && store.selectedGarment == nil)
            }
        } content: {
            ClothTrainerWorkspaceLayout(store: store)
            .focusedSceneValue(\.nativeToolActions, nativeActions)
        }
        .toolWindowChromeMode(.embedded)
    }

    private var nativeActions: NativeToolActions {
        NativeToolActions(
            run: store.runState.isRunning ? nil : { store.startTraining() },
            stop: store.runState.isRunning ? { store.cancelTraining() } : nil,
            refresh: { store.refresh() },
            validate: { store.refreshCapability() },
            revealArtifact: { store.revealWeights() },
            copyCommand: { store.copyCommandToPasteboard() },
            openReport: { store.openPrompt() }
        )
    }
}

@MainActor
private struct ClothTrainerWorkspaceLayout: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        GeometryReader { proxy in
            let widths = columnWidths(for: proxy.size.width)
            HStack(alignment: .top, spacing: 12) {
                GarmentPickerView(store: store)
                    .frame(width: widths.sidebar)
                    .frame(maxHeight: .infinity)
                    .glassSurface(radius: 18)
                    .toolLayoutIdentity("ClothTrainer.sidebar.visible")

                ViewportPane(title: "Training Workbench", symbolName: "tshirt.fill") {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            TrainingConfigView(store: store)
                            LiveTrainingMonitorView(store: store)
                        }
                        .padding(14)
                    }
                    .toolContentScrollEdge()
                }
                .frame(minWidth: widths.centerMin, maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .glassSurface(radius: 18)
                .toolLayoutIdentity("ClothTrainer.workbench.visible")

                RightPaneView(store: store)
                    .frame(width: widths.inspector)
                    .frame(maxHeight: .infinity)
                    .glassSurface(radius: 18)
                    .toolLayoutIdentity("ClothTrainer.inspector.visible")
            }
            .padding(.top, 12)
            .padding(.horizontal, 12)
            .padding(.bottom, 72)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .background(Color.clear)
        }
    }

    private func columnWidths(for totalWidth: CGFloat) -> (sidebar: CGFloat, centerMin: CGFloat, inspector: CGFloat) {
        let usableWidth = max(0, totalWidth - 48)
        switch usableWidth {
        case ..<1120:
            return (220, 420, 300)
        case ..<1320:
            return (240, 500, 330)
        default:
            return (270, 560, 370)
        }
    }
}

@MainActor
private struct GarmentPickerView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        InspectorColumn {
            ClothTrainerCard("Garments", symbolName: "tshirt") {
                if store.garments.isEmpty {
                    HonestStartView(
                        symbolName: "tshirt",
                        title: "Import Garments",
                        message: "Import .garment files to build a local training catalog. Files marked cloth_simulated = false stay visible as ineligible references.",
                        backendStatus: store.workerStatus,
                        schemaHint: "Expected worker event schema: \(ClothTrainingEvent.currentSchema)"
                    )
                    Button {
                        store.importGarments()
                    } label: {
                        Label("Import Garments", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(store.garments) { garment in
                            GarmentRow(garment: garment, selected: garment.id == store.selectedGarmentID) {
                                store.selectedGarmentID = garment.id
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "minus.circle")
                        .symbolRenderingMode(.hierarchical)
                    Text("Not cloth-simulated (\(store.ineligibleGarments.count))")
                    Spacer(minLength: 0)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(EvoToolsTheme.secondaryLabel)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(store.ineligibleGarments) { garment in
                        Text(garment.displayName)
                            .font(.caption)
                            .foregroundStyle(EvoToolsTheme.secondaryLabel)
                            .help(garment.ineligibilityReason ?? "")
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(radius: 8)
        }
    }
}

private struct ClothTrainerCard<Content: View>: View {
    let title: String
    let symbolName: String?
    let content: () -> Content

    init(
        _ title: String,
        symbolName: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.symbolName = symbolName
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let symbolName {
                    Image(systemName: symbolName)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(EvoToolsTheme.accent)
                }
                Text(title)
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(EvoToolsTheme.secondaryLabel)
                Spacer(minLength: 0)
            }

            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassSurface(radius: 12)
    }
}

private struct GarmentRow: View {
    let garment: GarmentRecord
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon
                VStack(alignment: .leading, spacing: 3) {
                    Text(garment.displayName)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    Text(garment.url.lastPathComponent)
                        .font(.caption2.monospaced())
                        .foregroundStyle(EvoToolsTheme.secondaryLabel)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                StatusChip(chipLabel, state: chipState, symbolName: chipSymbol)
            }
            .padding(8)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(rowFill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(rowStroke, lineWidth: 0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(garment.displayName)
        .accessibilityValue(selected ? "\(chipLabel), selected" : chipLabel)
        .accessibilityHint(selected ? "Current garment" : "Select garment")
    }

    private var icon: some View {
        Image(systemName: "tshirt.fill")
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(selected ? EvoToolsTheme.accent : EvoToolsTheme.secondaryLabel)
            .frame(width: 28, height: 28)
            .glassPill()
    }

    private var rowFill: Color {
        selected ? EvoToolsTheme.accent.opacity(0.12) : Color.clear
    }

    private var rowStroke: Color {
        selected ? EvoToolsTheme.accent.opacity(0.42) : EvoToolsTheme.separator.opacity(0.22)
    }

    private var chipLabel: String {
        switch garment.trainingState {
        case .missing: return "untrained"
        case .trained: return "trained"
        case .stale: return "stale"
        }
    }

    private var chipState: StatusChip.State {
        switch garment.trainingState {
        case .missing: return .warning
        case .trained: return .success
        case .stale: return .danger
        }
    }

    private var chipSymbol: String {
        switch garment.trainingState {
        case .missing: return "clock"
        case .trained: return "checkmark.seal"
        case .stale: return "exclamationmark.triangle"
        }
    }
}

@MainActor
private struct TrainingConfigView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        ClothTrainerCard("Configuration", symbolName: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                    GridRow {
                        ClothConfigLabel("Preset")
                        Picker("Preset", selection: Binding(
                            get: { store.selectedPreset },
                            set: { store.applyPreset($0) }
                        )) {
                            ForEach(ClothTrainingPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 128, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("Samples")
                        Stepper(value: $store.config.sampleCount, in: 500...50_000, step: 500) {
                            Text("\(store.config.sampleCount)").font(.caption.monospaced())
                        }
                        .frame(width: 120, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("Epochs")
                        Stepper(value: $store.config.epochCount, in: 25...2_000, step: 25) {
                            Text("\(store.config.epochCount)").font(.caption.monospaced())
                        }
                        .frame(width: 120, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("Batch")
                        Picker("Batch size", selection: $store.config.batchSize) {
                            ForEach([16, 32, 64, 128, 256], id: \.self) { Text("\($0)").tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 260, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("XPBD backend")
                        Picker("XPBD backend", selection: $store.config.backend) {
                            ForEach(ClothTrainingConfig.Backend.allCases) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 320, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("Chip lane")
                        Picker("Apple Silicon tier", selection: $store.config.appleSiliconTier) {
                            ForEach(ClothTrainingConfig.AppleSiliconTier.allCases) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 320, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("MPS memory")
                        Picker("MPS memory", selection: $store.config.mpsMemoryMode) {
                            ForEach(ClothTrainingConfig.MPSMemoryMode.allCases) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 320, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("Learning rate")
                        TextField("Learning rate", value: $store.config.learningRate, format: .number.precision(.fractionLength(6)))
                            .evoTextFieldChrome()
                            .frame(width: 128, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("Weight decay")
                        TextField("Weight decay", value: $store.config.weightDecay, format: .number.precision(.fractionLength(6)))
                            .evoTextFieldChrome()
                            .frame(width: 128, alignment: .leading)
                    }
                    GridRow {
                        ClothConfigLabel("Seed")
                        TextField("Seed", text: $store.config.seed)
                            .evoTextFieldChrome()
                            .frame(width: 128, alignment: .leading)
                    }
                }

                Toggle("Resume XPBD cache", isOn: $store.config.resumeFromCache)
                Text("\(store.config.appleSiliconEstimateSummary) for \(store.config.sampleCount) samples x \(store.config.epochCount) epochs. The worker pins MPS memory, Metal matmul, Accelerate/NEON threads, and CoreML export policy.")
                    .font(.caption)
                    .foregroundStyle(EvoToolsTheme.secondaryLabel)

                HStack(spacing: 8) {
                    Button {
                        store.startTraining()
                    } label: {
                        Label("Train", systemImage: "play.fill")
                    }
                    .evoGlassButtonStyle(.prominent)
                    .disabled(store.runState.isRunning || store.selectedGarment == nil)

                    Button {
                        store.cancelTraining()
                    } label: {
                        Label("Cancel", systemImage: "stop.fill")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(!store.runState.isRunning)
                }
            }
        }
    }
}

private struct ClothConfigLabel: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(EvoToolsTheme.secondaryLabel)
            .frame(width: 104, alignment: .trailing)
    }
}

@MainActor
private struct LiveTrainingMonitorView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        ClothTrainerCard("Live Monitor", symbolName: "waveform.path.ecg") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    StatusChip(store.currentPhase, state: phaseState, symbolName: phaseSymbol)
                    if store.sampleProgress.total > 0 {
                        ProgressView(value: Double(store.sampleProgress.current), total: Double(store.sampleProgress.total))
                            .accessibilityLabel("Sample generation progress")
                    }
                    if store.epochProgress.total > 0 {
                        ProgressView(value: Double(store.epochProgress.current), total: Double(store.epochProgress.total))
                            .accessibilityLabel("Training epoch progress")
                    }
                }
                LossCurveView(points: store.lossPoints)
                    .frame(height: 160)
                if let latest = store.latestIntermediateOBJ {
                    StatusChip("OBJ \(URL(fileURLWithPath: latest).lastPathComponent)", state: .info, symbolName: "cube")
                }
                if let hash = store.latestWeightsHash {
                    Text(hash)
                        .font(.caption.monospaced())
                        .foregroundStyle(EvoToolsTheme.secondaryLabel)
                        .textSelection(.enabled)
                }
                if let error = store.lastError {
                    ErrorBanner(message: error, kind: .error)
                }
                LiveLogView(log: store.liveLog, minHeight: 170, title: "Worker output")
            }
        }
    }

    private var phaseState: StatusChip.State {
        switch store.runState {
        case .failed: return .danger
        case .cancelled: return .warning
        case .succeeded: return .success
        case .running: return .info
        case .idle: return .neutral
        }
    }

    private var phaseSymbol: String {
        switch store.runState {
        case .running: return "play.circle"
        case .succeeded: return "checkmark.seal"
        case .failed: return "xmark.octagon"
        case .cancelled: return "stop.circle"
        case .idle: return "circle"
        }
    }
}

private struct LossCurveView: View {
    let points: [LossPoint]

    var body: some View {
        GeometryReader { proxy in
            let values = points.map(\.total).filter { $0.isFinite && $0 > 0 }
            let maxValue = values.max() ?? 1
            let minValue = values.min() ?? 0
            Canvas { context, size in
                var grid = Path()
                for index in 0...4 {
                    let y = size.height * CGFloat(index) / 4.0
                    grid.move(to: CGPoint(x: 0, y: y))
                    grid.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(grid, with: .color(EvoToolsTheme.separator.opacity(0.35)), lineWidth: 0.7)

                guard points.count > 1 else { return }
                var path = Path()
                for (index, point) in points.enumerated() {
                    let x = CGFloat(index) / CGFloat(max(points.count - 1, 1)) * size.width
                    let normalized = normalized(point.total, min: minValue, max: maxValue)
                    let y = size.height - normalized * size.height
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                context.stroke(path, with: .color(EvoToolsTheme.accent), lineWidth: 2.0)
            }
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(points.isEmpty ? "Awaiting loss events" : "Total loss")
                        .font(.caption.weight(.semibold))
                    Text(points.last.map { String(format: "%.5f", $0.total) } ?? "cloth_train.event.v1")
                        .font(.caption2.monospaced())
                        .foregroundStyle(EvoToolsTheme.secondaryLabel)
                }
                .padding(10)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .glassSurface()
        }
        .accessibilityLabel("Loss curve")
    }

    private func normalized(_ value: Double, min: Double, max: Double) -> CGFloat {
        guard max > min else { return 0.5 }
        let clamped = Swift.max(min, Swift.min(max, value))
        return CGFloat((clamped - min) / (max - min))
    }
}

@MainActor
private struct RightPaneView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        InspectorColumn {
            Picker("Right pane", selection: $store.selectedTab) {
                ForEach(ClothTrainerTab.allCases) { tab in
                    Text(tab.displayName).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch store.selectedTab {
            case .viewport:
                ViewportPaneView(store: store)
            case .queue:
                CatalogQueueView(store: store)
            case .cooked:
                CookedWeightsBrowserView(store: store)
            case .compare:
                CompareWeightsView(store: store)
            case .lab:
                ClothTrainerLabView(store: store)
            }
        }
    }
}

@MainActor
private struct ViewportPaneView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        ClothTrainerCard("Preview", symbolName: "cube.transparent") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(store.selectedGarment?.displayName ?? "No garment selected")
                        .font(.callout.weight(.semibold))
                    Spacer()
                    StatusChip("shaded", state: .success, symbolName: "lightspectrum.horizontal")
                }
                ClothTrainingMetalViewport(snapshot: metalSnapshot)
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        HStack(spacing: 8) {
                            Label("Bind", systemImage: "pin")
                            Label("Model", systemImage: "brain")
                            Label("XPBD", systemImage: "waveform.path.ecg")
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.84))
                        .padding(10)
                    }
                    .overlay(alignment: .bottomLeading) {
                        Text(viewportCaption)
                            .font(.caption.monospaced())
                            .foregroundStyle(.white.opacity(0.72))
                            .padding(10)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Metal cloth training viewport")
                    .accessibilityValue("\(store.selectedGarment?.displayName ?? "No garment selected"), shaded bind/model/XPBD preview")
                Text("Metal viewport: shaded bind pose, learned model output, and XPBD training reference animate from live worker events.")
                    .font(.caption)
                    .foregroundStyle(EvoToolsTheme.secondaryLabel)
            }
        }
    }

    private var metalSnapshot: ClothMetalPreviewSnapshot {
        ClothMetalPreviewSnapshot(
            sampleCurrent: store.sampleProgress.current,
            sampleTotal: store.sampleProgress.total,
            epochCurrent: store.epochProgress.current,
            epochTotal: store.epochProgress.total,
            latestLoss: store.lossPoints.last?.total,
            isTraining: store.runState.isRunning
        )
    }

    private var viewportCaption: String {
        let loss = store.lossPoints.last.map { String(format: "loss %.5f", $0.total) } ?? "loss --"
        return "samples \(store.sampleProgress.current)/\(store.sampleProgress.total) · epochs \(store.epochProgress.current)/\(store.epochProgress.total) · \(loss)"
    }
}

@MainActor
private struct CatalogQueueView: View {
    @ObservedObject var store: ClothTrainerStore
    @State private var includeTrained = false

    var body: some View {
        ClothTrainerCard("Catalog Queue", symbolName: "list.bullet.rectangle") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    StatusChip("\(store.queueProgress.completed)/\(store.queueProgress.total)", state: queueState, symbolName: "checklist")
                    StatusChip(manifestLabel, state: manifestState, symbolName: "doc.badge.gearshape")
                    Toggle("Include trained", isOn: $includeTrained)
                        .toggleStyle(.switch)
                    Spacer(minLength: 4)
                }
                HStack(spacing: 8) {
                    EvoMetricCard(title: "Trained", value: "\(store.catalogManifest?.trained ?? trainedCount)", delta: nil)
                    EvoMetricCard(title: "Stale", value: "\(store.catalogManifest?.stale ?? staleCount)", delta: nil)
                    EvoMetricCard(title: "Missing", value: "\(store.catalogManifest?.missing ?? missingCount)", delta: nil)
                }
                HStack(spacing: 8) {
                    Button {
                        store.prepareCatalogQueue(includeTrained: includeTrained)
                    } label: {
                        Label("Plan", systemImage: "text.badge.checkmark")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(store.runState.isRunning)

                    Button {
                        store.startCatalogQueue(includeTrained: includeTrained)
                    } label: {
                        Label("Run", systemImage: "play.fill")
                    }
                    .evoGlassButtonStyle(.prominent)
                    .disabled(store.runState.isRunning)

                    Button {
                        store.stopCatalogQueue()
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(!store.runState.isRunning && store.queueProgress.total == store.queueProgress.completed)
                }
                HStack(spacing: 8) {
                    Button {
                        store.runCatalogStatus()
                    } label: {
                        Label("Manifest", systemImage: "doc.badge.gearshape")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(store.runState.isRunning)

                    Button {
                        store.copyCatalogStatusCommandToPasteboard()
                    } label: {
                        Label("Copy Manifest Command", systemImage: "doc.on.doc")
                    }
                    .evoGlassButtonStyle(.standard)
                }
                if let manifest = store.catalogManifest {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(manifest.manifestPath)
                            .font(.caption2.monospaced())
                            .foregroundStyle(EvoToolsTheme.secondaryLabel)
                            .lineLimit(1)
                        ForEach(manifest.rows.prefix(4)) { row in
                            HStack(spacing: 8) {
                                StatusChip(row.state, state: state(for: row.state), symbolName: symbol(for: row.state))
                                Text(row.garmentName ?? URL(fileURLWithPath: row.garmentPath).deletingPathExtension().lastPathComponent)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Spacer()
                                Text(row.weightsHash ?? "--")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(EvoToolsTheme.secondaryLabel)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(8)
                    .glassSurface(radius: 8)
                }
                if let summary = store.queueSummary {
                    HStack(spacing: 8) {
                        EvoMetricCard(title: "Done", value: "\(summary.succeeded)", delta: nil)
                        EvoMetricCard(title: "Failed", value: "\(summary.failed)", delta: nil)
                        EvoMetricCard(title: "Time", value: Self.duration(summary.durationSeconds), delta: nil)
                    }
                }
                if store.catalogQueue.isEmpty {
                    HonestStartView(
                        symbolName: "list.bullet.rectangle",
                        title: "Queue Empty",
                        message: "Plan the queue to train missing or stale cloth-simulated garments with the current preset."
                    )
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(store.catalogQueue) { item in
                            ClothQueueRow(item: item)
                        }
                    }
                }
                Button {
                    store.retryFailedQueueItems()
                } label: {
                    Label("Retry Failed", systemImage: "arrow.clockwise")
                }
                .evoGlassButtonStyle(.standard)
                .disabled(store.runState.isRunning || !store.catalogQueue.contains(where: { $0.state == .failed || $0.state == .cancelled }))
            }
        }
    }

    private var queueState: StatusChip.State {
        if store.catalogQueue.contains(where: { $0.state == .failed }) { return .danger }
        if store.catalogQueue.contains(where: { $0.state == .running }) { return .info }
        if !store.catalogQueue.isEmpty && store.queueProgress.completed == store.queueProgress.total { return .success }
        return .neutral
    }

    private var trainedCount: Int {
        store.garments.filter { $0.trainingState == .trained }.count
    }

    private var staleCount: Int {
        store.garments.filter { $0.trainingState == .stale }.count
    }

    private var missingCount: Int {
        store.garments.filter { $0.trainingState == .missing }.count
    }

    private var manifestLabel: String {
        guard let manifest = store.catalogManifest else { return "manifest --" }
        return "\(manifest.trained)/\(manifest.total) manifest"
    }

    private var manifestState: StatusChip.State {
        guard let manifest = store.catalogManifest else { return .neutral }
        if manifest.error > 0 { return .danger }
        if manifest.stale > 0 || manifest.missing > 0 { return .warning }
        return .success
    }

    private func state(for raw: String) -> StatusChip.State {
        switch raw {
        case "trained": return .success
        case "stale", "missing": return .warning
        case "error": return .danger
        default: return .neutral
        }
    }

    private func symbol(for raw: String) -> String {
        switch raw {
        case "trained": return "checkmark.seal"
        case "stale": return "exclamationmark.triangle"
        case "missing": return "clock"
        case "error": return "xmark.octagon"
        default: return "circle"
        }
    }

    private static func duration(_ seconds: TimeInterval?) -> String {
        guard let seconds else { return "--" }
        if seconds < 60 { return "\(Int(seconds.rounded()))s" }
        return "\(Int(seconds / 60))m"
    }
}

private struct ClothQueueRow: View {
    let item: ClothTrainingQueueItem

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text("\(item.samples) samples")
                    Text("\(item.epochs) epochs")
                    Text(item.backend.displayName)
                    if let latestLoss = item.latestLoss {
                        Text(String(format: "%.5f", latestLoss))
                    }
                }
                .font(.caption2.monospaced())
                .foregroundStyle(EvoToolsTheme.secondaryLabel)
            }
            Spacer(minLength: 8)
            StatusChip(item.state.displayName, state: chipState, symbolName: symbol)
        }
        .padding(8)
        .glassSurface(radius: 8)
    }

    private var symbol: String {
        switch item.state {
        case .pending: return "clock"
        case .running: return "play.circle"
        case .succeeded: return "checkmark.seal"
        case .failed: return "xmark.octagon"
        case .cancelled: return "stop.circle"
        }
    }

    private var chipState: StatusChip.State {
        switch item.state {
        case .pending: return .neutral
        case .running: return .info
        case .succeeded: return .success
        case .failed: return .danger
        case .cancelled: return .warning
        }
    }

    private var color: Color {
        switch chipState {
        case .success: return .green
        case .danger: return .red
        case .warning: return .orange
        case .info: return EvoToolsTheme.accent
        case .neutral: return EvoToolsTheme.secondaryLabel
        }
    }
}

@MainActor
private struct CookedWeightsBrowserView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        ClothTrainerCard("Cooked Weights", symbolName: "shippingbox") {
            if store.cookedWeights.isEmpty {
                HonestStartView(
                    symbolName: "shippingbox",
                    title: "No Cooked Weights",
                    message: "Cooked neural cloth weights will appear under assets/neural_cloth_weights after the local worker exports .cloth_weights or .mlpackage files."
                ) {
                    Button { store.revealWeights() } label: {
                        Label("Reveal Folder", systemImage: "arrow.up.right.square")
                    }
                    .evoGlassButtonStyle(.standard)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(store.cookedWeights) { weight in
                        HStack {
                            Image(systemName: weight.kind == "mlpackage" ? "cube.box.fill" : "doc.text.fill")
                                .foregroundStyle(EvoToolsTheme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(weight.garmentID).font(.caption.weight(.semibold))
                                Text(weight.url.lastPathComponent)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(EvoToolsTheme.secondaryLabel)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text(Self.size(weight.sizeBytes))
                                .font(.caption2.monospaced())
                                .foregroundStyle(EvoToolsTheme.secondaryLabel)
                        }
                        .padding(8)
                        .glassSurface(radius: 8)
                    }
                }
            }
        }
    }

    private static func size(_ bytes: Int64) -> String {
        let kb = Double(bytes) / 1024.0
        if kb > 1024 { return String(format: "%.1f MB", kb / 1024.0) }
        return String(format: "%.0f KB", kb)
    }
}

@MainActor
private struct CompareWeightsView: View {
    @ObservedObject var store: ClothTrainerStore
    private let poses = ["bind", "shoulder_twist_45deg", "shoulder_twist_90deg", "deep_lean"]

    var body: some View {
        ClothTrainerCard("Compare", symbolName: "arrow.left.arrow.right") {
            VStack(alignment: .leading, spacing: 12) {
                if store.nativeWeights.isEmpty {
                    HonestStartView(
                        symbolName: "doc.text.magnifyingglass",
                        title: "No Native Weights",
                        message: "Train or import .cloth_weights artifacts before comparing deformation outputs."
                    )
                } else {
                    Picker("Left", selection: $store.selectedCompareLeftID) {
                        ForEach(store.nativeWeights) { weight in
                            Text("\(weight.garmentID)/\(weight.url.lastPathComponent)").tag(Optional(weight.id))
                        }
                    }
                    Picker("Right", selection: $store.selectedCompareRightID) {
                        ForEach(store.nativeWeights) { weight in
                            Text("\(weight.garmentID)/\(weight.url.lastPathComponent)").tag(Optional(weight.id))
                        }
                    }
                    Picker("Pose", selection: $store.comparePose) {
                        ForEach(poses, id: \.self) { pose in
                            Text(pose.replacingOccurrences(of: "_", with: " ")).tag(pose)
                        }
                    }
                    .pickerStyle(.menu)
                }
                HStack(spacing: 8) {
                    EvoMetricCard(title: "RMS", value: metric(store.comparisonReport?.rmsDeltaMeters), delta: nil)
                    EvoMetricCard(title: "Max", value: metric(store.comparisonReport?.maxDeltaMeters), delta: nil)
                    EvoMetricCard(title: "Verts", value: store.comparisonReport.map { "\($0.vertexCount)" } ?? "--", delta: nil)
                }
                ComparisonDeltaView(report: store.comparisonReport)
                    .frame(height: 94)
                    .glassSurface(radius: 8)
                HStack(spacing: 8) {
                    Button { store.runComparison() } label: {
                        Label("Compare", systemImage: "arrow.left.arrow.right")
                    }
                    .evoGlassButtonStyle(.prominent)
                    .disabled(store.runState.isRunning || store.selectedCompareLeft == nil || store.selectedCompareRight == nil)

                    Button { store.copyCompareCommandToPasteboard() } label: {
                        Label("Copy Command", systemImage: "doc.on.doc")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(store.currentCompareShellCommand() == nil)
                }
                if let report = store.comparisonReport {
                    Text("OBJ exports: \(URL(fileURLWithPath: report.leftOBJ).lastPathComponent), \(URL(fileURLWithPath: report.rightOBJ).lastPathComponent)")
                        .font(.caption2.monospaced())
                        .foregroundStyle(EvoToolsTheme.secondaryLabel)
                        .lineLimit(1)
                }
            }
        }
    }

    private func metric(_ value: Double?) -> String {
        guard let value else { return "--" }
        if value < 0.001 { return String(format: "%.2fmm", value * 1000.0) }
        return String(format: "%.4fm", value)
    }
}

private struct ComparisonDeltaView: View {
    let report: ClothComparisonReport?

    var body: some View {
        Canvas { context, size in
            let maxDelta = max(report?.maxDeltaMeters ?? 0, 0.0001)
            let rms = min(max((report?.rmsDeltaMeters ?? 0) / maxDelta, 0), 1)
            let mean = min(max((report?.meanDeltaMeters ?? 0) / maxDelta, 0), 1)
            let bars: [(CGFloat, Color)] = [
                (CGFloat(mean), EvoToolsTheme.accent),
                (CGFloat(rms), .orange),
                (report == nil ? 0 : 1, .red.opacity(0.72)),
            ]
            for (index, bar) in bars.enumerated() {
                let y = 18 + CGFloat(index) * 24
                let track = CGRect(x: 18, y: y, width: size.width - 36, height: 10)
                context.fill(Path(roundedRect: track, cornerRadius: 5), with: .color(EvoToolsTheme.separator.opacity(0.35)))
                let fill = CGRect(x: track.minX, y: track.minY, width: track.width * bar.0, height: track.height)
                context.fill(Path(roundedRect: fill, cornerRadius: 5), with: .color(bar.1))
            }
        }
        .overlay(alignment: .topLeading) {
            Text(report == nil ? "Awaiting comparison" : "mean / rms / max delta")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(EvoToolsTheme.secondaryLabel)
                .padding(10)
        }
        .accessibilityLabel("Cloth comparison delta chart")
    }
}

@MainActor
private struct ClothTrainerLabView: View {
    @ObservedObject var store: ClothTrainerStore

    var body: some View {
        ClothTrainerCard("Lab", symbolName: "testtube.2") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    StatusChip(appleSiliconStatus, state: appleSiliconState, symbolName: "apple.logo")
                    StatusChip(coreMLStatus, state: coreMLState, symbolName: "cube.box")
                    StatusChip(parityStatus, state: parityState, symbolName: "waveform.path.ecg")
                }
                HStack(spacing: 8) {
                    EvoMetricCard(title: "Chip", value: store.appleSiliconProfile?.chipTier.uppercased() ?? "--", delta: nil)
                    EvoMetricCard(title: "Threads", value: store.appleSiliconProfile.map { "\($0.workerThreads)" } ?? "--", delta: nil)
                    EvoMetricCard(title: "Batch", value: store.appleSiliconProfile.map { "\($0.recommendedBatchSize)" } ?? "--", delta: nil)
                }
                HStack(spacing: 8) {
                    Stepper(value: $store.paritySampleCount, in: 1...64, step: 1) {
                        Text("\(store.paritySampleCount) samples")
                            .font(.caption.monospaced())
                    }
                    TextField("Tolerance", value: $store.parityToleranceMeters, format: .number.precision(.fractionLength(5)))
                        .evoTextFieldChrome()
                        .frame(width: 92)
                }
                HStack(spacing: 8) {
                    Button { store.runAppleSiliconProbe() } label: {
                        Label("Silicon", systemImage: "cpu")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(store.runState.isRunning)

                    Button { store.applyAppleSiliconRecommendation() } label: {
                        Label("Apply", systemImage: "wand.and.stars")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(store.appleSiliconProfile == nil || store.runState.isRunning)

                    Button { store.runEnvironmentProbe() } label: {
                        Label("Probe", systemImage: "stethoscope")
                    }
                    .evoGlassButtonStyle(.standard)
                    .disabled(store.runState.isRunning)

                    Button { store.runParityCheck() } label: {
                        Label("Parity", systemImage: "play.fill")
                    }
                    .evoGlassButtonStyle(.prominent)
                    .disabled(store.runState.isRunning || store.selectedGarment == nil)

                    Button { store.copyCoreMLInstallCommandToPasteboard() } label: {
                        Label("CoreML", systemImage: "doc.on.doc")
                    }
                    .evoGlassButtonStyle(.standard)
                }
                HStack(spacing: 8) {
                    EvoMetricCard(title: "Mean", value: metric(store.parityReport?.meanDeltaMeters), delta: nil)
                    EvoMetricCard(title: "RMS", value: metric(store.parityReport?.rmsDeltaMeters), delta: nil)
                    EvoMetricCard(title: "Max", value: metric(store.parityReport?.maxDeltaMeters), delta: nil)
                }
                if let error = store.parityReport?.error {
                    ErrorBanner(message: error, kind: .warning)
                }
                if let profile = store.appleSiliconProfile {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(profile.chipName) · \(profile.memoryGB) GB · CoreML \(profile.coreMLComputeUnits)")
                            .font(.caption.weight(.semibold))
                        Text("NEON \(yes(profile.supportsNEON)) · Accelerate \(yes(profile.supportsAccelerate)) · ANE inference \(yes(profile.supportsANEInference)) · M5 GPU NA \(yes(profile.supportsM5GPUNeuralAccelerators))")
                            .font(.caption2.monospaced())
                            .foregroundStyle(EvoToolsTheme.secondaryLabel)
                            .lineLimit(2)
                    }
                    .padding(8)
                    .glassSurface(radius: 8)
                }
                if !store.environmentReport.isEmpty {
                    ScrollView {
                        Text(store.environmentReport)
                            .font(.caption.monospaced())
                            .foregroundStyle(EvoToolsTheme.secondaryLabel)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                    }
                    .frame(maxHeight: 140)
                    .glassSurface(radius: 8)
                }
            }
        }
    }

    private var coreMLStatus: String {
        switch store.coreMLAvailable {
        case .some(true): return "CoreML ready"
        case .some(false): return "CoreML skip"
        case .none: return "CoreML unknown"
        }
    }

    private var appleSiliconStatus: String {
        guard let profile = store.appleSiliconProfile else { return "silicon unknown" }
        return profile.appleSilicon ? profile.chipTier.uppercased() : "unsupported"
    }

    private var appleSiliconState: StatusChip.State {
        guard let profile = store.appleSiliconProfile else { return .neutral }
        return profile.appleSilicon ? .success : .danger
    }

    private var coreMLState: StatusChip.State {
        switch store.coreMLAvailable {
        case .some(true): return .success
        case .some(false): return .warning
        case .none: return .neutral
        }
    }

    private var parityStatus: String {
        guard let report = store.parityReport else { return "parity idle" }
        return "parity \(report.status)"
    }

    private var parityState: StatusChip.State {
        guard let report = store.parityReport else { return .neutral }
        switch report.status {
        case "pass": return .success
        case "fail": return .danger
        default: return .warning
        }
    }

    private func metric(_ value: Double?) -> String {
        guard let value else { return "--" }
        if value < 0.001 { return String(format: "%.2fmm", value * 1000.0) }
        return String(format: "%.4fm", value)
    }

    private func yes(_ value: Bool) -> String {
        value ? "yes" : "no"
    }
}

public struct TrainClothGarmentIntent: AppIntent {
    public static let title: LocalizedStringResource = "Train Cloth Garment"
    public static let description = IntentDescription("Open Cloth Trainer with a garment training plan.")
    public static let openAppWhenRun = true

    @Parameter(title: "Garment")
    public var garment: String

    @Parameter(title: "Preset", default: "default")
    public var preset: String

    public init() {}

    @MainActor public func perform() async throws -> some IntentResult & ProvidesDialog {
        EvoIntentRouter.shared.requestOpen(
            toolID: ClothTrainerKit.metadata.id,
            plan: EvoToolIntentPlan(
                id: "cloth_trainer.train",
                summary: "Train \(garment) with \(preset) preset",
                toolID: ClothTrainerKit.metadata.id,
                commandID: ClothTrainerCommands.workerModuleCommand.id,
                proposedArguments: ["--garment", garment, "--preset", preset],
                requiresHumanConfirmation: false
            )
        )
        return .result(dialog: "Opening Cloth Trainer for \(garment).")
    }
}

public struct CompareClothWeightsIntent: AppIntent {
    public static let title: LocalizedStringResource = "Compare Cloth Weights"
    public static let openAppWhenRun = true

    @Parameter(title: "Left Weights")
    public var left: String
    @Parameter(title: "Right Weights")
    public var right: String

    public init() {}

    @MainActor public func perform() async throws -> some IntentResult & ProvidesDialog {
        EvoIntentRouter.shared.requestOpen(
            toolID: ClothTrainerKit.metadata.id,
            plan: EvoToolIntentPlan(
                id: "cloth_trainer.compare",
                summary: "Compare cloth weights",
                toolID: ClothTrainerKit.metadata.id,
                commandID: ClothTrainerCommands.compareWeightsCommand.id,
                proposedArguments: [left, right],
                requiresHumanConfirmation: false
            )
        )
        return .result(dialog: "Opening Cloth Trainer comparison.")
    }
}

public struct ExportClothInspectionMeshIntent: AppIntent {
    public static let title: LocalizedStringResource = "Export Cloth Inspection Mesh"
    @Parameter(title: "Weights Path")
    public var weights: String

    public init() {}

    @MainActor public func perform() async throws -> some IntentResult & ProvidesDialog {
        EvoIntentRouter.shared.requestOpen(
            toolID: ClothTrainerKit.metadata.id,
            plan: EvoToolIntentPlan(
                id: "cloth_trainer.export_mesh",
                summary: "Export cloth inspection mesh",
                toolID: ClothTrainerKit.metadata.id,
                commandID: ClothTrainerCommands.exportInspectionMeshCommand.id,
                proposedArguments: ["--weights", weights],
                requiresHumanConfirmation: false
            )
        )
        return .result(dialog: "Exporting an inspection mesh.")
    }
}

public struct RevealCookedClothWeightsIntent: AppIntent {
    public static let title: LocalizedStringResource = "Reveal Cooked Cloth Weights"
    public static let openAppWhenRun = true

    public init() {}

    @MainActor public func perform() async throws -> some IntentResult & ProvidesDialog {
        EvoIntentRouter.shared.requestOpen(
            toolID: ClothTrainerKit.metadata.id,
            plan: EvoToolIntentPlan(
                id: "cloth_trainer.reveal",
                summary: "Reveal cooked cloth weights",
                toolID: ClothTrainerKit.metadata.id,
                commandID: ClothTrainerCommands.revealCookedWeightsCommand.id,
                proposedArguments: [],
                requiresHumanConfirmation: false
            )
        )
        return .result(dialog: "Revealing cooked cloth weights.")
    }
}

public struct RunFullClothCatalogBakeIntent: AppIntent {
    public static let title: LocalizedStringResource = "Run Full Cloth Catalog Bake"
    public static let openAppWhenRun = true

    public init() {}

    @MainActor public func perform() async throws -> some IntentResult & ProvidesDialog {
        EvoIntentRouter.shared.requestOpen(
            toolID: ClothTrainerKit.metadata.id,
            plan: EvoToolIntentPlan(
                id: "cloth_trainer.full_catalog_bake",
                summary: "Run full cloth catalog bake",
                toolID: ClothTrainerKit.metadata.id,
                commandID: ClothTrainerCommands.fullCatalogBakeCommand.id,
                proposedArguments: ["--bake-all", "--catalog", "tools/cloth_train/catalog.tsv", "--manifest-out", "assets/neural_cloth_weights/manifest.json", "--emit-events"],
                requiresHumanConfirmation: true,
                warnings: ["Long-running bake; confirm inside the tool before starting."]
            )
        )
        return .result(dialog: "Queued the full cloth catalog bake.")
    }
}

public struct RunClothXPBDParityLabIntent: AppIntent {
    public static let title: LocalizedStringResource = "Run Cloth XPBD Parity Lab"
    public static let openAppWhenRun = true

    @Parameter(title: "Samples", default: 8)
    public var samples: Int

    public init() {}

    @MainActor public func perform() async throws -> some IntentResult & ProvidesDialog {
        EvoIntentRouter.shared.requestOpen(
            toolID: ClothTrainerKit.metadata.id,
            plan: EvoToolIntentPlan(
                id: "cloth_trainer.parity_lab",
                summary: "Run cloth XPBD parity lab",
                toolID: ClothTrainerKit.metadata.id,
                commandID: ClothTrainerCommands.parityLabCommand.id,
                proposedArguments: ["--parity-check", "--samples", "\(samples)"],
                requiresHumanConfirmation: true,
                warnings: ["Uses CPU and Metal XPBD sample generation for comparison."]
            )
        )
        return .result(dialog: "Opening the cloth XPBD parity lab.")
    }
}

public struct ClothTrainerShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TrainClothGarmentIntent(),
            phrases: ["Train cloth garment in \(.applicationName)"],
            shortTitle: "Train Cloth",
            systemImageName: "tshirt.fill"
        )
        AppShortcut(
            intent: RevealCookedClothWeightsIntent(),
            phrases: ["Reveal cooked cloth weights in \(.applicationName)"],
            shortTitle: "Reveal Cloth Weights",
            systemImageName: "shippingbox.fill"
        )
        AppShortcut(
            intent: RunClothXPBDParityLabIntent(),
            phrases: ["Run cloth parity lab in \(.applicationName)"],
            shortTitle: "Cloth Parity",
            systemImageName: "testtube.2"
        )
    }
}
