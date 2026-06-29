import Metal
import MetalKit
import QuartzCore
import simd
import SwiftUI

public struct ClothMetalPreviewSnapshot: Equatable, Sendable {
    public var sampleCurrent: Int
    public var sampleTotal: Int
    public var epochCurrent: Int
    public var epochTotal: Int
    public var latestLoss: Double?
    public var isTraining: Bool

    public init(
        sampleCurrent: Int,
        sampleTotal: Int,
        epochCurrent: Int,
        epochTotal: Int,
        latestLoss: Double?,
        isTraining: Bool
    ) {
        self.sampleCurrent = sampleCurrent
        self.sampleTotal = sampleTotal
        self.epochCurrent = epochCurrent
        self.epochTotal = epochTotal
        self.latestLoss = latestLoss
        self.isTraining = isTraining
    }
}

public struct ClothTrainingMetalViewport: NSViewRepresentable {
    public var snapshot: ClothMetalPreviewSnapshot

    public init(snapshot: ClothMetalPreviewSnapshot) {
        self.snapshot = snapshot
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(snapshot: snapshot)
    }

    public func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0.026, green: 0.031, blue: 0.035, alpha: 1.0)
        view.preferredFramesPerSecond = 60
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.delegate = context.coordinator
        context.coordinator.configure(for: view)
        return view
    }

    public func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.snapshot = snapshot
        context.coordinator.configure(for: view)
    }

    public final class Coordinator: NSObject, MTKViewDelegate {
        var snapshot: ClothMetalPreviewSnapshot

        private var device: MTLDevice?
        private var commandQueue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var vertexBuffer: MTLBuffer?
        private var vertices: [ClothVertex] = []
        private var panelScratch: [ClothPanelPoint] = []
        private var startTime = CACurrentMediaTime()

        init(snapshot: ClothMetalPreviewSnapshot) {
            self.snapshot = snapshot
            super.init()
        }

        @MainActor
        func configure(for view: MTKView) {
            guard device == nil, let metalDevice = view.device else { return }
            device = metalDevice
            commandQueue = metalDevice.makeCommandQueue()
            pipeline = makePipeline(device: metalDevice, pixelFormat: view.colorPixelFormat)
        }

        public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        public func draw(in view: MTKView) {
            guard let device,
                  let commandQueue,
                  let pipeline,
                  let descriptor = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable,
                  let commandBuffer = commandQueue.makeCommandBuffer(),
                  let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
                return
            }

            vertices.removeAll(keepingCapacity: true)
            buildVertices(size: view.drawableSize, into: &vertices)
            let byteCount = max(vertices.count * MemoryLayout<ClothVertex>.stride, 1)
            if vertexBuffer == nil || (vertexBuffer?.length ?? 0) < byteCount {
                vertexBuffer = device.makeBuffer(length: byteCount, options: [.storageModeShared])
            }
            if let vertexBuffer, !vertices.isEmpty {
                vertices.withUnsafeBytes { rawBuffer in
                    if let baseAddress = rawBuffer.baseAddress {
                        vertexBuffer.contents().copyMemory(from: baseAddress, byteCount: byteCount)
                    }
                }
                encoder.setRenderPipelineState(pipeline)
                encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count)
            }
            encoder.endEncoding()
            commandBuffer.present(drawable)
            commandBuffer.commit()
        }

        private func buildVertices(size: CGSize, into out: inout [ClothVertex]) {
            let width = max(Float(size.width), 1)
            let height = max(Float(size.height), 1)
            let elapsed = Float(CACurrentMediaTime() - startTime)
            let sampleProgress = snapshot.sampleTotal > 0
                ? Float(snapshot.sampleCurrent) / Float(snapshot.sampleTotal)
                : 0
            let epochProgress = snapshot.epochTotal > 0
                ? Float(snapshot.epochCurrent) / Float(snapshot.epochTotal)
                : 0
            let loss = Float(snapshot.latestLoss ?? 0.25)
            let motion = snapshot.isTraining ? elapsed : 0
            if out.capacity < 14_000 {
                out.reserveCapacity(14_000)
            }

            appendPanel(
                to: &out,
                centerX: width * 0.18,
                width: width * 0.22,
                height: height * 0.74,
                yMid: height * 0.53,
                phase: motion * 0.8,
                amplitude: 0.015,
                baseColor: simd_float3(0.72, 0.82, 0.86),
                pixelSize: size
            )
            appendPanel(
                to: &out,
                centerX: width * 0.50,
                width: width * 0.25,
                height: height * 0.78,
                yMid: height * 0.53,
                phase: motion * 1.25 + epochProgress * 8,
                amplitude: 0.035 + min(loss, 1) * 0.035,
                baseColor: simd_float3(0.18, 0.78, 0.86),
                pixelSize: size
            )
            appendPanel(
                to: &out,
                centerX: width * 0.82,
                width: width * 0.25,
                height: height * 0.78,
                yMid: height * 0.53,
                phase: motion * 1.45 + sampleProgress * 10,
                amplitude: 0.055,
                baseColor: simd_float3(0.97, 0.63, 0.24),
                pixelSize: size
            )
            appendProgress(
                to: &out,
                sampleProgress: sampleProgress,
                epochProgress: epochProgress,
                pixelSize: size
            )
        }

        private func appendPanel(
            to out: inout [ClothVertex],
            centerX: Float,
            width: Float,
            height: Float,
            yMid: Float,
            phase: Float,
            amplitude: Float,
            baseColor: simd_float3,
            pixelSize: CGSize
        ) {
            let cols = 24
            let rows = 32
            let pointCount = rows * cols
            if panelScratch.count != pointCount {
                panelScratch = Array(
                    repeating: ClothPanelPoint(position: .zero, color: simd_float4(1, 1, 1, 1)),
                    count: pointCount
                )
            }
            for row in 0..<rows {
                let v = Float(row) / Float(rows - 1)
                for col in 0..<cols {
                    let u = Float(col) / Float(cols - 1)
                    panelScratch[row * cols + col] = panelPoint(
                        u: u,
                        v: v,
                        centerX: centerX,
                        width: width,
                        height: height,
                        yMid: yMid,
                        phase: phase,
                        amplitude: amplitude,
                        baseColor: baseColor,
                        pixelSize: pixelSize
                    )
                }
            }

            let shadowColor = simd_float4(0.0, 0.0, 0.0, 0.22)
            let shadowOffset = simd_float2(0.018, -0.026)
            for row in 0..<(rows - 1) {
                for col in 0..<(cols - 1) {
                    let p00 = panelScratch[row * cols + col].position + shadowOffset
                    let p10 = panelScratch[row * cols + col + 1].position + shadowOffset
                    let p01 = panelScratch[(row + 1) * cols + col].position + shadowOffset
                    let p11 = panelScratch[(row + 1) * cols + col + 1].position + shadowOffset
                    appendTriangle(&out, ClothPanelPoint(position: p00, color: shadowColor),
                                   ClothPanelPoint(position: p01, color: shadowColor),
                                   ClothPanelPoint(position: p10, color: shadowColor))
                    appendTriangle(&out, ClothPanelPoint(position: p10, color: shadowColor),
                                   ClothPanelPoint(position: p01, color: shadowColor),
                                   ClothPanelPoint(position: p11, color: shadowColor))
                }
            }

            for row in 0..<(rows - 1) {
                for col in 0..<(cols - 1) {
                    let p00 = panelScratch[row * cols + col]
                    let p10 = panelScratch[row * cols + col + 1]
                    let p01 = panelScratch[(row + 1) * cols + col]
                    let p11 = panelScratch[(row + 1) * cols + col + 1]
                    appendTriangle(&out, p00, p01, p10)
                    appendTriangle(&out, p10, p01, p11)
                }
            }
        }

        private func panelPoint(
            u: Float,
            v: Float,
            centerX: Float,
            width: Float,
            height: Float,
            yMid: Float,
            phase: Float,
            amplitude: Float,
            baseColor: simd_float3,
            pixelSize: CGSize
        ) -> ClothPanelPoint {
            let taper = 0.78 + v * 0.24
            let y = yMid - height * 0.48 + v * height
            let rowSway = sin(v * 7.0 + phase) * amplitude * width
            let fold = clothHeight(u: u, v: v, phase: phase, amplitude: amplitude)
            let seamTension = pow(abs(u - 0.5) * 2.0, 1.7)
            let x = centerX + (u - 0.5) * width * taper + rowSway
            let position = normalized(
                x: x,
                y: y + fold * height * 0.42,
                pixelSize: pixelSize
            )

            let du: Float = 1.0 / 23.0
            let dv: Float = 1.0 / 31.0
            let dzdu = clothHeight(u: min(1, u + du), v: v, phase: phase, amplitude: amplitude)
                - clothHeight(u: max(0, u - du), v: v, phase: phase, amplitude: amplitude)
            let dzdv = clothHeight(u: u, v: min(1, v + dv), phase: phase, amplitude: amplitude)
                - clothHeight(u: u, v: max(0, v - dv), phase: phase, amplitude: amplitude)
            let normal = simd_normalize(simd_float3(-dzdu * 9.0, -dzdv * 7.0, 1.0))
            let keyLight = simd_normalize(simd_float3(-0.34, -0.42, 0.84))
            let rimLight = simd_normalize(simd_float3(0.62, 0.16, 0.76))
            let lambert = max(0, simd_dot(normal, keyLight))
            let rim = pow(max(0, simd_dot(normal, rimLight)), 2.0)
            let verticalWarmth = 0.88 + v * 0.16
            let edgeDarkening = 1.0 - seamTension * 0.18
            let shade = (0.42 + lambert * 0.52 + rim * 0.16) * verticalWarmth * edgeDarkening
            let highlight = pow(max(0, sin((u + v) * 7.0 + phase)), 10.0) * 0.16
            let shaded = simd_clamp(
                baseColor * shade + simd_float3(repeating: highlight),
                simd_float3(repeating: 0.0),
                simd_float3(repeating: 1.0)
            )
            return ClothPanelPoint(position: position, color: simd_float4(shaded, 0.98))
        }

        private func clothHeight(u: Float, v: Float, phase: Float, amplitude: Float) -> Float {
            let broadFold = sin(u * 11.0 + v * 5.0 + phase) * amplitude
            let verticalFold = sin(v * 12.0 + phase * 0.8) * amplitude * 0.55
            let collarLift = exp(-pow((v - 0.08) * 8.0, 2.0)) * amplitude * 0.75
            return broadFold + verticalFold + collarLift
        }

        private func appendProgress(
            to out: inout [ClothVertex],
            sampleProgress: Float,
            epochProgress: Float,
            pixelSize: CGSize
        ) {
            let w = Float(pixelSize.width)
            let h = Float(pixelSize.height)
            let left = w * 0.08
            let right = w * 0.92
            let sampleY0 = h * 0.085
            let epochY0 = h * 0.126
            let barHeight = max(h * 0.014, 3)
            let base = simd_float4(0.18, 0.22, 0.24, 0.82)
            let sample = simd_float4(0.17, 0.82, 0.90, 0.96)
            let epoch = simd_float4(0.96, 0.62, 0.24, 0.96)
            appendRect(&out, x0: left, x1: right, y0: sampleY0, y1: sampleY0 + barHeight, color: base, pixelSize: pixelSize)
            appendRect(&out, x0: left, x1: right, y0: epochY0, y1: epochY0 + barHeight, color: base, pixelSize: pixelSize)
            appendRect(&out, x0: left, x1: left + (right - left) * clamped(sampleProgress, 0, 1), y0: sampleY0, y1: sampleY0 + barHeight, color: sample, pixelSize: pixelSize)
            appendRect(&out, x0: left, x1: left + (right - left) * clamped(epochProgress, 0, 1), y0: epochY0, y1: epochY0 + barHeight, color: epoch, pixelSize: pixelSize)
        }

        private func appendRect(
            _ out: inout [ClothVertex],
            x0: Float,
            x1: Float,
            y0: Float,
            y1: Float,
            color: simd_float4,
            pixelSize: CGSize
        ) {
            guard x1 > x0 else { return }
            let p00 = ClothPanelPoint(position: normalized(x: x0, y: y0, pixelSize: pixelSize), color: color)
            let p10 = ClothPanelPoint(position: normalized(x: x1, y: y0, pixelSize: pixelSize), color: color)
            let p01 = ClothPanelPoint(position: normalized(x: x0, y: y1, pixelSize: pixelSize), color: color)
            let p11 = ClothPanelPoint(position: normalized(x: x1, y: y1, pixelSize: pixelSize), color: color)
            appendTriangle(&out, p00, p01, p10)
            appendTriangle(&out, p10, p01, p11)
        }

        private func appendTriangle(_ out: inout [ClothVertex], _ a: ClothPanelPoint, _ b: ClothPanelPoint, _ c: ClothPanelPoint) {
            out.append(ClothVertex(position: a.position, color: a.color))
            out.append(ClothVertex(position: b.position, color: b.color))
            out.append(ClothVertex(position: c.position, color: c.color))
        }

        private func normalized(x: Float, y: Float, pixelSize: CGSize) -> simd_float2 {
            simd_float2(
                (x / max(Float(pixelSize.width), 1)) * 2 - 1,
                1 - (y / max(Float(pixelSize.height), 1)) * 2
            )
        }

        private func clamped(_ value: Float, _ lower: Float, _ upper: Float) -> Float {
            min(max(value, lower), upper)
        }

        private func makePipeline(device: MTLDevice, pixelFormat: MTLPixelFormat) -> MTLRenderPipelineState? {
            let source = """
            #include <metal_stdlib>
            using namespace metal;
            struct ClothVertex { float2 position; float4 color; };
            struct RasterVertex { float4 position [[position]]; float4 color; };
            vertex RasterVertex cloth_vertex(uint id [[vertex_id]], const device ClothVertex* vertices [[buffer(0)]]) {
                RasterVertex out;
                out.position = float4(vertices[id].position, 0.0, 1.0);
                out.color = vertices[id].color;
                return out;
            }
            fragment float4 cloth_fragment(RasterVertex in [[stage_in]]) {
                return in.color;
            }
            """
            guard let library = try? device.makeLibrary(source: source, options: nil),
                  let vertex = library.makeFunction(name: "cloth_vertex"),
                  let fragment = library.makeFunction(name: "cloth_fragment") else {
                return nil
            }
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = vertex
            descriptor.fragmentFunction = fragment
            descriptor.colorAttachments[0].pixelFormat = pixelFormat
            descriptor.colorAttachments[0].isBlendingEnabled = true
            descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
            descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            descriptor.colorAttachments[0].sourceAlphaBlendFactor = .one
            descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: descriptor)
        }
    }
}

private struct ClothPanelPoint {
    var position: simd_float2
    var color: simd_float4
}

private struct ClothVertex {
    var position: simd_float2
    var color: simd_float4
}
