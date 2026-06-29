import XCTest
@testable import ClothTrainerKit

final class ClothTrainerEventTests: XCTestCase {
    func test_eventDecoderAcceptsVersionedJsonLinesAndSkipsOtherSchemas() {
        var decoder = TrainingEventLineDecoder()

        let events = decoder.ingest("""
        {"schema":"cloth_train.event.v0","kind":"epoch_done","epoch":1}
        {"schema":"cloth_train.event.v1","kind":"phase_start","phase":"training","total_epochs":200}
        {"schema":"cloth_train.event.v1","kind":"epoch_done","epoch":1,"loss_total":0.25,"loss_recon":0.2}

        """)

        XCTAssertEqual(events.map(\.kind), ["phase_start", "epoch_done"])
        XCTAssertEqual(events.first?.phase, "training")
        XCTAssertEqual(events.last?.epoch, 1)
        XCTAssertEqual(events.last?.lossTotal, 0.25)
    }

    func test_eventDecoderBuffersPartialLines() {
        var decoder = TrainingEventLineDecoder()
        XCTAssertTrue(decoder.ingest(#"{"schema":"cloth_train.event.v1","kind":"sample_progress""#).isEmpty)
        let events = decoder.ingest(#","current":4,"total":10}"# + "\n")
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].current, 4)
        XCTAssertEqual(events[0].total, 10)
    }
}

final class ClothTrainerStandaloneProjectTests: XCTestCase {
    func test_standaloneProjectCarriesPublishableXcodeSurface() throws {
        let root = try packageRoot()
        let requiredPaths = [
            "project.yml",
            "ClothTrainerStandalone.xcodeproj/project.pbxproj",
            "Support/XcodeProjectStub/main.swift",
            "script/build_and_run.sh",
            "Resources/AppIcons/ClothTrainerStandalone.icns",
            "Standalone/Sources/ClothTrainerStandalone/ClothTrainerStandaloneApp.swift",
        ]

        for relativePath in requiredPaths {
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: root.appendingPathComponent(relativePath).path),
                "Missing expected ClothTrainerStandalone project file: \(relativePath)"
            )
        }
    }

    func test_standaloneProjectMetadataUsesProductBundleIdentity() throws {
        let root = try packageRoot()
        let spec = try String(contentsOf: root.appendingPathComponent("project.yml"), encoding: .utf8)
        let script = try String(contentsOf: root.appendingPathComponent("script/build_and_run.sh"), encoding: .utf8)
        let packageManifest = try String(contentsOf: root.appendingPathComponent("Package.swift"), encoding: .utf8)
        let kitSource = try String(
            contentsOf: root.appendingPathComponent("Sources/ClothTrainerKit/ClothTrainerKit.swift"),
            encoding: .utf8
        )

        XCTAssertTrue(spec.contains("PRODUCT_BUNDLE_IDENTIFIER: dev.indietools.NeuralClothTrainer"))
        XCTAssertTrue(spec.contains("INFOPLIST_KEY_CFBundleDisplayName: \"Neural Cloth Trainer\""))
        XCTAssertTrue(spec.contains("dist/Neural Cloth Trainer.app"))
        XCTAssertFalse(spec.contains("dist/" + "ClothTrainerStandalone" + ".app"))
        XCTAssertTrue(spec.contains("ARCHS: arm64"))
        XCTAssertTrue(script.contains("BUNDLE_ID=\"dev.indietools.NeuralClothTrainer\""))
        XCTAssertTrue(script.contains("APP_DISPLAY_NAME=\"Neural Cloth Trainer\""))
        XCTAssertTrue(script.contains("APP_BUNDLE_NAME=\"Neural Cloth Trainer\""))
        XCTAssertTrue(script.contains("$DIST_ROOT/$APP_BUNDLE_NAME.app"))
        XCTAssertTrue(script.contains("swift build"))
        XCTAssertTrue(script.contains("--product \"$APP_NAME\""))
        XCTAssertTrue(script.contains("codesign --verify --deep --strict \"$SIGNED_APP_BUNDLE\""))
        XCTAssertFalse(script.contains("TOOLS_ROOT"))
        XCTAssertTrue(packageManifest.contains("name: \"NeuralClothTrainer\""))
        XCTAssertTrue(packageManifest.contains("StandaloneSupport/EvoToolsCommon"))
        XCTAssertTrue(packageManifest.contains("StandaloneSupport/EvoToolsIntentKit"))
        XCTAssertTrue(kitSource.contains("displayName: \"Neural Cloth Trainer\""))
        XCTAssertTrue(kitSource.contains("bundleIdentifier: \"dev.indietools.NeuralClothTrainer\""))
        XCTAssertTrue(kitSource.contains("summary: \"Train PBNS neural cloth weights for cloth-simulated garments\""))
        let oldBundlePrefix = "com." + "evo" + "ar" + "ena"
        XCTAssertFalse(spec.contains(oldBundlePrefix))
        XCTAssertFalse(script.contains(oldBundlePrefix))
        XCTAssertFalse(kitSource.contains(oldBundlePrefix))
        XCTAssertFalse(kitSource.contains("star" + "ship garments"))
    }

    func test_clothTrainerUsesSharedLiquidGlassChrome() throws {
        let root = try packageRoot()
        let source = try String(
            contentsOf: root.appendingPathComponent("Sources/ClothTrainerKit/ClothTrainerKit.swift"),
            encoding: .utf8
        )

        XCTAssertTrue(source.contains("ToolWindow(metadata: ClothTrainerKit.metadata)"))
        XCTAssertTrue(source.contains("ClothTrainerWorkspaceLayout(store: store)"))
        XCTAssertTrue(source.contains("public func importGarments()"))
        XCTAssertTrue(source.contains("panel.allowedContentTypes = [UTType(filenameExtension: \"garment\") ?? .data]"))
        XCTAssertTrue(source.contains("Imported Garments"))
        XCTAssertTrue(source.contains("Button { store.importGarments() }"))
        XCTAssertTrue(source.contains("title: \"Import Garments\""))
        XCTAssertTrue(source.contains("defaultValue: \"\""))
        XCTAssertTrue(source.contains("capability = .available(executablePath: \"Local cloth worker ready\")"))
        XCTAssertTrue(source.contains("ClothTrainer.sidebar.visible"))
        XCTAssertTrue(source.contains("ClothTrainer.workbench.visible"))
        XCTAssertTrue(source.contains("ClothTrainer.inspector.visible"))
        XCTAssertTrue(source.contains("ClothTrainerCard(\"Garments\""))
        XCTAssertTrue(source.contains("Text(\"Not cloth-simulated"))
        XCTAssertTrue(source.contains(".toolWindowChromeMode(.embedded)"))
        XCTAssertTrue(source.contains(".padding(.top, 12)"))
        XCTAssertTrue(source.contains(".padding(.bottom, 72)"))
        XCTAssertTrue(source.contains(".labelsHidden()"))
        XCTAssertTrue(source.contains("private struct ClothConfigLabel"))
        XCTAssertTrue(source.contains(".frame(width: 104, alignment: .trailing)"))
        XCTAssertTrue(source.contains(".frame(width: 320, alignment: .leading)"))
        XCTAssertFalse(source.contains("ToolSplitLayout("))
        XCTAssertFalse(source.contains("InspectorCard(\"Garments\""))
        XCTAssertFalse(source.contains("DisclosureGroup(\"Not cloth-simulated"))
        XCTAssertTrue(source.contains(".evoGlassButtonStyle(.prominent)"))
        XCTAssertTrue(source.contains(".glassSurface(radius: 8)"))
        XCTAssertTrue(source.contains(".toolContentScrollEdge()"))
        XCTAssertTrue(source.contains(".accessibilityElement(children: .ignore)"))
        XCTAssertTrue(source.contains(".accessibilityValue(\"\\(store.selectedGarment?.displayName ?? \"No garment selected\"), shaded bind/model/XPBD preview\")"))
        XCTAssertTrue(source.contains("Button(action: action)"))
        XCTAssertTrue(source.contains(".buttonStyle(.plain)"))
        XCTAssertTrue(source.contains(".accessibilityLabel(garment.displayName)"))
        XCTAssertTrue(source.contains(".accessibilityValue(selected ? \"\\(chipLabel), selected\" : chipLabel)"))
        XCTAssertTrue(source.contains(".accessibilityHint(selected ? \"Current garment\" : \"Select garment\")"))
        XCTAssertFalse(source.contains(".onTapGesture { store.selectedGarmentID = garment.id }"))
        XCTAssertTrue(source.contains("@Published public private(set) var garments: [GarmentRecord] = []"))
        XCTAssertFalse(source.contains("sampleCatalog"))
        XCTAssertFalse(source.contains("defaultCatalog"))
        XCTAssertFalse(source.contains("sampleGarment"))
        XCTAssertFalse(source.contains(".background(.regularMaterial)"))
    }

    func test_standaloneWindowUsesProductName() throws {
        let root = try packageRoot()
        let source = try String(
            contentsOf: root.appendingPathComponent("Standalone/Sources/ClothTrainerStandalone/ClothTrainerStandaloneApp.swift"),
            encoding: .utf8
        )

        XCTAssertTrue(source.contains("title: \"Neural Cloth Trainer\""))
        XCTAssertFalse(source.contains("title: \"Cloth Trainer\""))
    }

    private func packageRoot() throws -> URL {
        var url = URL(fileURLWithPath: #filePath)
        while url.path != "/" {
            if url.lastPathComponent == "ClothTrainerKitTests" {
                let root = url
                    .deletingLastPathComponent()
                    .deletingLastPathComponent()
                XCTAssertTrue(["ClothTrainerKit", "neural-cloth-trainer"].contains(root.lastPathComponent))
                return root
            }
            url.deleteLastPathComponent()
        }
        throw XCTSkip("Could not locate ClothTrainerKit package root from #filePath")
    }
}

final class ClothCatalogScannerTests: XCTestCase {
    func test_scannerSeparatesEligibleAndIneligibleGarments() throws {
        let root = try makeFixtureRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let garmentRoot = root.appendingPathComponent("assets/garments", isDirectory: true)
        try FileManager.default.createDirectory(at: garmentRoot, withIntermediateDirectories: true)
        try """
        {
          "id": "demo_cloak",
          "display_name": "Demo Cloak",
          "cloth_simulated": true,
          "vertex_count": 4096
        }
        """.write(to: garmentRoot.appendingPathComponent("demo_cloak.garment"), atomically: true, encoding: .utf8)
        try """
        {
          "id": "rigid_jumpsuit",
          "display_name": "Rigid Jumpsuit",
          "cloth_simulated": false,
          "vertex_count": 1200
        }
        """.write(to: garmentRoot.appendingPathComponent("rigid_jumpsuit.garment"), atomically: true, encoding: .utf8)

        let snapshot = ClothCatalogScanner.scan(repoRoot: root)

        XCTAssertTrue(snapshot.garmentRootExists)
        XCTAssertEqual(snapshot.eligible.map(\.id), ["demo_cloak"])
        XCTAssertEqual(snapshot.eligible.first?.vertexCount, 4096)
        XCTAssertEqual(snapshot.ineligible.map(\.id), ["rigid_jumpsuit"])
    }

    func test_cookedWeightsScannerFindsNativeWeights() throws {
        let root = try makeFixtureRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let weights = root.appendingPathComponent("assets/neural_cloth_weights/demo_cloak", isDirectory: true)
        try FileManager.default.createDirectory(at: weights, withIntermediateDirectories: true)
        try Data([0x43, 0x4c, 0x54, 0x48]).write(to: weights.appendingPathComponent("v1.cloth_weights"))

        let records = ClothCatalogScanner.scanCookedWeights(root: root.appendingPathComponent("assets/neural_cloth_weights", isDirectory: true))

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].garmentID, "demo_cloak")
        XCTAssertEqual(records[0].kind, "cloth_weights")
        XCTAssertNotNil(records[0].hash)
    }

    func test_explicitFalseClothSimulatedOverridesFilenameHeuristic() throws {
        let root = try makeFixtureRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let garmentRoot = root.appendingPathComponent("assets/garments/canonical", isDirectory: true)
        try FileManager.default.createDirectory(at: garmentRoot, withIntermediateDirectories: true)
        try """
        {
          "id": "demo_cloak",
          "display_name": "Demo Cloak",
          "cloth_simulated": false,
          "vertex_count": 80
        }
        """.write(to: garmentRoot.appendingPathComponent("demo_cloak.garment"), atomically: true, encoding: .utf8)

        let snapshot = ClothCatalogScanner.scan(repoRoot: root)

        XCTAssertTrue(snapshot.eligible.isEmpty)
        XCTAssertEqual(snapshot.ineligible.map(\.id), ["demo_cloak"])
    }

    func test_staleTrainingAndCookedDirectoryWhenGarmentChangesAfterWeights() throws {
        let root = try makeFixtureRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let garmentRoot = root.appendingPathComponent("assets/garments/canonical", isDirectory: true)
        let weightsRoot = root.appendingPathComponent("assets/neural_cloth_weights/demo_cloak", isDirectory: true)
        try FileManager.default.createDirectory(at: garmentRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: weightsRoot, withIntermediateDirectories: true)
        let garmentURL = garmentRoot.appendingPathComponent("demo_cloak.garment")
        let weightsURL = weightsRoot.appendingPathComponent("v1.cloth_weights")
        try """
        {
          "id": "demo_cloak",
          "display_name": "Demo Cloak",
          "cloth_simulated": true,
          "vertex_count": 80
        }
        """.write(to: garmentURL, atomically: true, encoding: .utf8)
        try Data([0x43, 0x4c, 0x54, 0x48]).write(to: weightsURL)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1_000)],
            ofItemAtPath: weightsURL.path
        )
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 2_000)],
            ofItemAtPath: garmentURL.path
        )

        let snapshot = ClothCatalogScanner.scan(repoRoot: root)
        let record = try XCTUnwrap(snapshot.eligible.first)

        XCTAssertEqual(record.trainingState, .stale)
        XCTAssertEqual(
            record.cookedDirectory?.resolvingSymlinksInPath().path,
            weightsRoot.resolvingSymlinksInPath().path
        )
    }

    private func makeFixtureRoot() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("cloth_trainer_tests_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

@MainActor
final class ClothTrainerStoreTests: XCTestCase {
    func test_storeIngestsTrainingEventsIntoProgressAndLossState() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("cloth_trainer_store_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = ClothTrainerStore(repoRoot: root)

        store.ingest(event: ClothTrainingEvent(kind: "phase_start", phase: "sample_generation", total: 100))
        store.ingest(event: ClothTrainingEvent(kind: "sample_progress", total: 100, current: 8))
        store.ingest(event: ClothTrainingEvent(kind: "phase_start", phase: "training", totalEpochs: 50))
        store.ingest(event: ClothTrainingEvent(kind: "epoch_done", epoch: 2, lossTotal: 0.125))

        XCTAssertEqual(store.sampleProgress.current, 8)
        XCTAssertEqual(store.sampleProgress.total, 100)
        XCTAssertEqual(store.epochProgress.current, 2)
        XCTAssertEqual(store.lossPoints.last?.total, 0.125)
    }

    func test_trainingEstimateScalesWithPreset() {
        XCTAssertLessThan(ClothTrainingConfig.quick.estimatedMinutesOnM5,
                          ClothTrainingConfig.quality.estimatedMinutesOnM5)
        XCTAssertGreaterThan(
            ClothTrainingConfig.quality.estimatedMinutes(on: .m1),
            ClothTrainingConfig.quality.estimatedMinutes(on: .m5)
        )
    }

    func test_registeredCommandPathsMatchRecoveredWorkerLayout() {
        XCTAssertEqual(
            ClothTrainerCommands.workerModuleCommand.executableCandidates,
            ["tools/cloth_train/cloth_train_cli"]
        )
        XCTAssertEqual(
            ClothTrainerCommands.fullCatalogBakeCommand.executableCandidates,
            ["tools/cloth_train/cloth_train_cli"]
        )
        XCTAssertEqual(ClothTrainerCommands.compareWeightsCommand.arguments.first, "--compare")
        XCTAssertEqual(ClothTrainerCommands.parityLabCommand.arguments.first, "--parity-check")
        XCTAssertEqual(ClothTrainerCommands.catalogStatusCommand.arguments.first, "--catalog-status")
        XCTAssertEqual(ClothTrainerCommands.environmentProbeCommand.arguments.first, "--verify-environment")
        XCTAssertEqual(ClothTrainerCommands.appleSiliconProfileCommand.arguments.first, "--apple-silicon-profile")
        XCTAssertTrue(ClothTrainerCommands.registeredCommands.contains { $0.id == "cloth_trainer.environment_probe" })
        XCTAssertEqual(ClothTrainerCommands.fullCatalogBakeCommand.arguments, [
            "--bake-all",
            "--catalog",
            "tools/cloth_train/catalog.tsv",
            "--manifest-out",
            "assets/neural_cloth_weights/manifest.json",
            "--emit-events",
        ])
    }

    func test_catalogManifestReportDecodesWorkerSchema() throws {
        let data = """
        {
          "schema": "cloth_train.catalog.v1",
          "catalog": "tools/cloth_train/catalog.tsv",
          "manifest_path": "assets/neural_cloth_weights/manifest.json",
          "generated_at_unix": 1770000000.0,
          "total": 1,
          "trained": 1,
          "stale": 0,
          "missing": 0,
          "error": 0,
          "apple_silicon": {
            "schema": "cloth_train.apple_silicon_profile.v1",
            "apple_silicon": true,
            "machine": "arm64",
            "chip_name": "Apple M5",
            "chip_tier": "m5",
            "memory_gb": 32,
            "logical_cpus": 10,
            "physical_cpus": 10,
            "performance_cpus": 6,
            "efficiency_cpus": 4,
            "mps_memory_mode": "performance",
            "supports_neon": true,
            "supports_accelerate": true,
            "supports_ane_inference": true,
            "supports_m5_gpu_neural_accelerators": true,
            "recommended_preset": "maxQuality",
            "recommended_samples": 24000,
            "recommended_epochs": 1200,
            "recommended_batch_size": 256,
            "recommended_xpbd_backend": "metal",
            "worker_threads": 6,
            "coreml_compute_units": "all",
            "ane_training": false,
            "environment": {
              "PYTORCH_ENABLE_MPS_FALLBACK": "1"
            },
            "notes": ["ANE is CoreML inference"]
          },
          "rows": [
            {
              "garment_path": "assets/garments/canonical/demo_cloak.garment",
              "out_dir": "assets/neural_cloth_weights/demo_cloak",
              "cloth_weights_path": "assets/neural_cloth_weights/demo_cloak/v1.cloth_weights",
              "mlpackage_path": "assets/neural_cloth_weights/demo_cloak/v1.mlpackage",
              "training_log_path": "assets/neural_cloth_weights/demo_cloak/training_log.json",
              "garment_id": 101,
              "garment_name": "cloth_fixture",
              "vertex_count": 80,
              "state": "trained",
              "cloth_weights_bytes": 5560,
              "mlpackage_status": "OWNER-BLOCKED:no-coremltools",
              "weights_hash": "0xEAF2652D45E98329",
              "training_backend": "numpy",
              "final_epoch_loss": 0.0125
            }
          ]
        }
        """.data(using: .utf8)!

        let report = try JSONDecoder().decode(ClothCatalogManifestReport.self, from: data)

        XCTAssertEqual(report.schema, ClothCatalogManifestReport.schema)
        XCTAssertEqual(report.trained, 1)
        XCTAssertEqual(report.appleSilicon?.chipTier, "m5")
        XCTAssertEqual(report.appleSilicon?.recommendedBatchSize, 256)
        XCTAssertEqual(report.appleSilicon?.aneTraining, false)
        XCTAssertEqual(report.rows.first?.weightsHash, "0xEAF2652D45E98329")
        XCTAssertEqual(report.rows.first?.finalEpochLoss, 0.0125)
    }

    func test_appleSiliconProfileReportDecodesWorkerSchema() throws {
        let data = """
        {
          "schema": "cloth_train.apple_silicon_profile.v1",
          "apple_silicon": true,
          "machine": "arm64",
          "chip_name": "Apple M4 Pro",
          "chip_tier": "m4",
          "memory_gb": 48,
          "logical_cpus": 14,
          "physical_cpus": 14,
          "performance_cpus": 10,
          "efficiency_cpus": 4,
          "mps_memory_mode": "balanced",
          "supports_neon": true,
          "supports_accelerate": true,
          "supports_ane_inference": true,
          "supports_m5_gpu_neural_accelerators": false,
          "recommended_preset": "overnight",
          "recommended_samples": 12000,
          "recommended_epochs": 600,
          "recommended_batch_size": 128,
          "recommended_xpbd_backend": "metal",
          "worker_threads": 10,
          "coreml_compute_units": "all",
          "ane_training": false,
          "torch_available": true,
          "torch_mps_available": true,
          "coremltools_available": false,
          "environment": {
            "OMP_NUM_THREADS": "10",
            "PYTORCH_MPS_PREFER_METAL": "1"
          },
          "notes": ["CoreML owns ANE inference"]
        }
        """.data(using: .utf8)!

        let report = try JSONDecoder().decode(ClothAppleSiliconProfile.self, from: data)

        XCTAssertEqual(report.schema, ClothAppleSiliconProfile.schema)
        XCTAssertEqual(report.chipTier, "m4")
        XCTAssertEqual(report.recommendedXPBDBackend, "metal")
        XCTAssertEqual(report.environment["OMP_NUM_THREADS"], "10")
        XCTAssertFalse(report.aneTraining)
    }

    func test_storeBuffersChunkedStructuredReports() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("cloth_trainer_chunked_report_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = ClothTrainerStore(repoRoot: root)
        let json = """
        {"schema":"cloth_train.apple_silicon_profile.v1","apple_silicon":true,"machine":"arm64","chip_name":"Apple M5","chip_tier":"m5","memory_gb":24,"logical_cpus":10,"physical_cpus":10,"performance_cpus":6,"efficiency_cpus":4,"mps_memory_mode":"balanced","supports_neon":true,"supports_accelerate":true,"supports_ane_inference":true,"supports_m5_gpu_neural_accelerators":true,"recommended_xpbd_backend":"metal","coreml_compute_units":"all","ane_training":false,"environment":{"OMP_NUM_THREADS":"6"},"notes":[],"recommended_preset":"maxQuality","recommended_samples":24000,"recommended_epochs":1200,"recommended_batch_size":256,"worker_threads":6,"mps_high_watermark_ratio":"0.90","mps_low_watermark_ratio":"0.78"}
        """

        let splitIndex = json.index(json.startIndex, offsetBy: json.count / 2)
        store.handleProcessText(String(json[..<splitIndex]))
        XCTAssertNil(store.appleSiliconProfile)

        store.handleProcessText(String(json[splitIndex...]) + "\n")
        XCTAssertEqual(store.appleSiliconProfile?.chipTier, "m5")
        XCTAssertEqual(store.appleSiliconProfile?.recommendedBatchSize, 256)
    }

    func test_launchArgumentsPassPathsThroughJsonDecoder() throws {
        let garment = GarmentRecord(
            id: "demo_cloak",
            displayName: "Demo Cloak",
            url: URL(fileURLWithPath: "/Users/example/Indie Cloth Project/assets/garments/canonical/demo_cloak.garment"),
            sourceHash: "fixture",
            vertexCount: 80,
            isEligible: true,
            ineligibilityReason: nil,
            trainingState: .missing,
            lastTrained: nil,
            cookedDirectory: nil
        )
        let args = ClothTrainingConfig.quick.launchArguments(
            garment: garment,
            outputDirectory: URL(fileURLWithPath: "/Users/example/Indie Cloth Project/assets/neural_cloth_weights/demo_cloak")
        )
        XCTAssertEqual(args.first, "-c")
        XCTAssertTrue(args[1].contains("json.loads(base64.b64decode"))
        XCTAssertTrue(args[1].contains("torch unavailable; NumPy fallback"))
        let prefix = #"base64.b64decode(""#
        let encodedStart = try XCTUnwrap(args[1].range(of: prefix)?.upperBound)
        let encodedEnd = try XCTUnwrap(args[1][encodedStart...].firstIndex(of: "\""))
        let encoded = String(args[1][encodedStart..<encodedEnd])
        let decoded = try XCTUnwrap(Data(base64Encoded: encoded))
        let decodedArgs = try XCTUnwrap(try JSONSerialization.jsonObject(with: decoded) as? [String])
        XCTAssertTrue(decodedArgs.contains("--apple-silicon-tier"))
        XCTAssertTrue(decodedArgs.contains("--mps-memory"))
        XCTAssertFalse(args[1].contains("\\/Users"))
    }

    func test_shellCommandQuotesPathsWithSpaces() {
        let garment = GarmentRecord(
            id: "demo_cloak",
            displayName: "Demo Cloak",
            url: URL(fileURLWithPath: "/Users/example/Indie Cloth Project/assets/garments/canonical/demo_cloak.garment"),
            sourceHash: "fixture",
            vertexCount: 80,
            isEligible: true,
            ineligibilityReason: nil,
            trainingState: .missing,
            lastTrained: nil,
            cookedDirectory: nil
        )
        let command = ClothTrainingConfig.quick.shellCommand(
            garment: garment,
            outputDirectory: URL(fileURLWithPath: "/Users/example/Indie Cloth Project/assets/neural_cloth_weights/demo_cloak"),
            python: URL(fileURLWithPath: "/Users/example/Python Builds/python3"),
            repoRoot: URL(fileURLWithPath: "/Users/example/Indie Cloth Project")
        )

        XCTAssertTrue(command.contains("cd '/Users/example/Indie Cloth Project'"))
        XCTAssertTrue(command.contains("'/Users/example/Python Builds/python3'"))
        XCTAssertTrue(command.contains("'/Users/example/Indie Cloth Project/assets/garments/canonical/demo_cloak.garment'"))
        XCTAssertTrue(command.contains("--emit-events"))
        XCTAssertTrue(command.contains("--apple-silicon-tier auto"))
        XCTAssertTrue(command.contains("--mps-memory balanced"))
    }

    func test_inspectionShellCommandUsesNativeWeightsAndQuotesPaths() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("Indie Cloth Project \(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let garmentRoot = root.appendingPathComponent("assets/garments/canonical", isDirectory: true)
        let weightsRoot = root.appendingPathComponent("assets/neural_cloth_weights/demo_cloak", isDirectory: true)
        try FileManager.default.createDirectory(at: garmentRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: weightsRoot, withIntermediateDirectories: true)
        let garmentURL = garmentRoot.appendingPathComponent("demo_cloak.garment")
        let weightsURL = weightsRoot.appendingPathComponent("v1.cloth_weights")
        try """
        {
          "id": "demo_cloak",
          "display_name": "Demo Cloak",
          "cloth_simulated": true,
          "vertex_count": 80
        }
        """.write(to: garmentURL, atomically: true, encoding: .utf8)
        try Data([0x43, 0x4c, 0x54, 0x48]).write(to: weightsURL)

        let store = ClothTrainerStore(repoRoot: root)
        let command = try XCTUnwrap(store.inspectionShellCommand(pose: "deep_lean"))

        XCTAssertTrue(command.contains("cd '\(root.path)'"))
        XCTAssertTrue(command.contains("-m cloth_train.cli --inspect"))
        XCTAssertTrue(command.contains("--weights '") && command.contains("assets/neural_cloth_weights/demo_cloak/v1.cloth_weights'"))
        XCTAssertTrue(command.contains("--garment '") && command.contains("assets/garments/canonical/demo_cloak.garment'"))
        XCTAssertTrue(command.contains("--pose deep_lean"))
    }

    func test_catalogQueuePlansOnlyMissingAndStaleGarmentsByDefault() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("cloth_trainer_queue_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let garmentRoot = root.appendingPathComponent("assets/garments/canonical", isDirectory: true)
        let trainedWeightsRoot = root.appendingPathComponent("assets/neural_cloth_weights/demo_cloak", isDirectory: true)
        try FileManager.default.createDirectory(at: garmentRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: trainedWeightsRoot, withIntermediateDirectories: true)
        let trainedURL = garmentRoot.appendingPathComponent("demo_cloak.garment")
        let staleURL = garmentRoot.appendingPathComponent("training_cape.garment")
        let missingURL = garmentRoot.appendingPathComponent("physics_poncho.garment")
        try Self.writeGarment(id: "demo_cloak", name: "Demo Cloak", to: trainedURL)
        try Self.writeGarment(id: "training_cape", name: "Training Cape", to: staleURL)
        try Self.writeGarment(id: "physics_poncho", name: "Physics Poncho", to: missingURL)
        let trainedWeights = trainedWeightsRoot.appendingPathComponent("v1.cloth_weights")
        try Data([0x43, 0x4c, 0x54, 0x48]).write(to: trainedWeights)
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("assets/neural_cloth_weights/training_cape", isDirectory: true),
            withIntermediateDirectories: true
        )
        let staleWeights = root.appendingPathComponent("assets/neural_cloth_weights/training_cape/v1.cloth_weights")
        try Data([0x43, 0x4c, 0x54, 0x48]).write(to: staleWeights)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 3_000)], ofItemAtPath: trainedWeights.path)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 2_000)], ofItemAtPath: trainedURL.path)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000)], ofItemAtPath: staleWeights.path)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 2_000)], ofItemAtPath: staleURL.path)

        let store = ClothTrainerStore(repoRoot: root)
        store.config.sampleCount = 2_000
        store.config.epochCount = 100
        store.prepareCatalogQueue()

        XCTAssertEqual(Set(store.catalogQueue.map(\.garmentID)), Set(["training_cape", "physics_poncho"]))
        XCTAssertTrue(store.catalogQueue.allSatisfy { $0.samples == 2_000 && $0.epochs == 100 })
    }

    func test_compareShellCommandUsesBothWeightInputs() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("Indie Cloth Project \(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let garment = GarmentRecord(
            id: "demo_cloak",
            displayName: "Demo Cloak",
            url: root.appendingPathComponent("assets/garments/canonical/demo_cloak.garment"),
            sourceHash: "fixture",
            vertexCount: 80,
            isEligible: true,
            ineligibilityReason: nil,
            trainingState: .trained,
            lastTrained: nil,
            cookedDirectory: nil
        )
        let left = CookedWeightRecord(
            id: "left",
            garmentID: "demo_cloak",
            url: root.appendingPathComponent("assets/neural_cloth_weights/demo_cloak/v1.cloth_weights"),
            kind: "cloth_weights",
            sizeBytes: 4,
            modifiedAt: nil,
            hash: nil
        )
        let right = CookedWeightRecord(
            id: "right",
            garmentID: "demo_cloak",
            url: root.appendingPathComponent("assets/neural_cloth_weights/demo_cloak/v2.cloth_weights"),
            kind: "cloth_weights",
            sizeBytes: 4,
            modifiedAt: nil,
            hash: nil
        )
        let store = ClothTrainerStore(repoRoot: root)
        let command = store.compareShellCommand(
            left: left,
            right: right,
            garment: garment,
            pose: "shoulder_twist_90deg",
            outDirectory: URL(fileURLWithPath: "/tmp/cloth compare"),
            python: URL(fileURLWithPath: "/Users/example/Python Builds/python3"),
            repoRoot: root
        )

        XCTAssertTrue(command.contains("-m cloth_train.cli --compare"))
        XCTAssertTrue(command.contains("--left '") && command.contains("v1.cloth_weights'"))
        XCTAssertTrue(command.contains("--right '") && command.contains("v2.cloth_weights'"))
        XCTAssertTrue(command.contains("--pose shoulder_twist_90deg"))
        XCTAssertTrue(command.contains("--out-dir '/tmp/cloth compare'"))
    }

    private static func writeGarment(id: String, name: String, to url: URL) throws {
        try """
        {
          "id": "\(id)",
          "display_name": "\(name)",
          "cloth_simulated": true,
          "vertex_count": 80
        }
        """.write(to: url, atomically: true, encoding: .utf8)
    }
}
