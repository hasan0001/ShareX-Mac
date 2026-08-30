import SwiftUI
import AppKit

// MARK: - Tool model

enum DrawingTool: String, CaseIterable, Identifiable {
    case arrow    = "Arrow"
    case rectangle = "Rectangle"
    case ellipse  = "Ellipse"
    case text     = "Text"
    case pen      = "Freehand"
    case blur     = "Blur"
    case crop     = "Crop"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .arrow:     return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .ellipse:   return "circle"
        case .text:      return "textformat"
        case .pen:       return "pencil"
        case .blur:      return "wand.and.stars"
        case .crop:      return "crop"
        }
    }
}

struct Annotation: Identifiable {
    let id = UUID()
    var tool: DrawingTool
    var color: Color
    var lineWidth: CGFloat
    var points: [CGPoint]  // start/end for shapes, path for pen
    var text: String = ""
}

// MARK: - ViewModel

@Observable
final class ImageEditorViewModel {
    var baseImage: NSImage
    var annotations: [Annotation] = []
    var currentTool: DrawingTool = .arrow
    var strokeColor: Color = .red
    var lineWidth: CGFloat = 3
    var currentAnnotation: Annotation?

    init(image: NSImage) {
        self.baseImage = image
    }

    func beginAnnotation(at point: CGPoint) {
        currentAnnotation = Annotation(
            tool: currentTool,
            color: strokeColor,
            lineWidth: lineWidth,
            points: [point]
        )
    }

    func continueAnnotation(to point: CGPoint) {
        currentAnnotation?.points.append(point)
    }

    func finishAnnotation() {
        if let a = currentAnnotation, a.points.count > 1 {
            annotations.append(a)
        }
        currentAnnotation = nil
    }

    func undo() {
        annotations.removeLast()
    }

    func renderFinal() -> NSImage? {
        let size = baseImage.size
        guard size != .zero else { return nil }

        return NSImage(size: size, flipped: false) { rect in
            self.baseImage.draw(in: rect)
            for annotation in self.annotations {
                self.draw(annotation: annotation, in: rect)
            }
            return true
        }
    }

    private func draw(annotation: Annotation, in rect: CGRect) {
        guard annotation.points.count >= 2 else { return }
        let nsColor = NSColor(annotation.color)
        nsColor.setStroke()
        nsColor.setFill()

        let path = NSBezierPath()
        path.lineWidth = annotation.lineWidth

        switch annotation.tool {
        case .rectangle:
            let r = CGRect(from: annotation.points[0], to: annotation.points.last!)
            path.appendRect(r)
            path.stroke()

        case .ellipse:
            let r = CGRect(from: annotation.points[0], to: annotation.points.last!)
            path.appendOval(in: r)
            path.stroke()

        case .arrow:
            drawArrow(from: annotation.points[0],
                      to: annotation.points.last!,
                      lineWidth: annotation.lineWidth,
                      color: nsColor)

        case .pen:
            path.move(to: annotation.points[0])
            for pt in annotation.points.dropFirst() { path.line(to: pt) }
            path.stroke()

        case .text:
            let text = annotation.text as NSString
            text.draw(at: annotation.points[0], withAttributes: [
                .foregroundColor: nsColor,
                .font: NSFont.systemFont(ofSize: 18, weight: .bold)
            ])

        case .blur, .crop:
            break // handled separately
        }
    }

    private func drawArrow(from: CGPoint, to: CGPoint, lineWidth: CGFloat, color: NSColor) {
        color.setStroke()
        color.setFill()

        let path = NSBezierPath()
        path.lineWidth = lineWidth
        path.move(to: from)
        path.line(to: to)
        path.stroke()

        // Arrowhead
        let angle = atan2(to.y - from.y, to.x - from.x)
        let headLen: CGFloat = max(lineWidth * 4, 14)
        let headAngle: CGFloat = .pi / 6

        let tip = to
        let left = CGPoint(x: tip.x - headLen * cos(angle - headAngle),
                           y: tip.y - headLen * sin(angle - headAngle))
        let right = CGPoint(x: tip.x - headLen * cos(angle + headAngle),
                            y: tip.y - headLen * sin(angle + headAngle))

        let head = NSBezierPath()
        head.move(to: tip)
        head.line(to: left)
        head.line(to: right)
        head.close()
        head.fill()
    }
}

// MARK: - View

struct ImageEditorView: View {
    @State var viewModel: ImageEditorViewModel
    let onFinish: (NSImage?) -> Void

    @State private var scale: CGFloat = 1
    @State private var showColorPicker = false

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            canvasArea
        }
        .frame(minWidth: 600, minHeight: 400)
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 12) {
            // Tools
            ForEach(DrawingTool.allCases) { tool in
                Button {
                    viewModel.currentTool = tool
                } label: {
                    Image(systemName: tool.systemImage)
                        .frame(width: 28, height: 28)
                        .background(viewModel.currentTool == tool
                            ? Color.accentColor.opacity(0.2) : .clear)
                        .cornerRadius(5)
                }
                .buttonStyle(.plain)
                .help(tool.rawValue)
            }

            Divider().frame(height: 24)

            // Color picker
            ColorPicker("", selection: $viewModel.strokeColor)
                .labelsHidden()
                .frame(width: 32)

            // Line width
            Slider(value: $viewModel.lineWidth, in: 1...20, step: 1)
                .frame(width: 80)
            Text("\(Int(viewModel.lineWidth))px")
                .font(.caption)
                .monospacedDigit()

            Divider().frame(height: 24)

            // Undo
            Button {
                if !viewModel.annotations.isEmpty { viewModel.undo() }
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .disabled(viewModel.annotations.isEmpty)
            .keyboardShortcut("z", modifiers: .command)

            Spacer()

            // Action buttons
            Button("Discard") { onFinish(nil) }
                .keyboardShortcut(.escape, modifiers: [])

            Button("Done") { onFinish(viewModel.renderFinal()) }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - Canvas

    private var canvasArea: some View {
        ScrollView([.horizontal, .vertical]) {
            ZStack {
                // Base image
                Image(nsImage: viewModel.baseImage)
                    .resizable()
                    .scaledToFit()

                // Annotation canvas overlay
                AnnotationCanvas(viewModel: viewModel)
                    .frame(width: viewModel.baseImage.size.width,
                           height: viewModel.baseImage.size.height)
            }
            .scaleEffect(scale)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - Canvas for drawing

struct AnnotationCanvas: NSViewRepresentable {
    var viewModel: ImageEditorViewModel

    func makeNSView(context: Context) -> AnnotationNSView {
        let v = AnnotationNSView()
        v.viewModel = viewModel
        return v
    }

    func updateNSView(_ view: AnnotationNSView, context: Context) {
        view.viewModel = viewModel
        view.needsDisplay = true
    }
}

final class AnnotationNSView: NSView {
    var viewModel: ImageEditorViewModel?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        viewModel?.beginAnnotation(at: flipY(pt))
    }

    override func mouseDragged(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        viewModel?.continueAnnotation(to: flipY(pt))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        viewModel?.finishAnnotation()
        needsDisplay = true
    }

    override func draw(_ rect: CGRect) {
        guard let vm = viewModel else { return }
        for ann in vm.annotations { drawAnnotation(ann) }
        if let current = vm.currentAnnotation { drawAnnotation(current) }
    }

    private func drawAnnotation(_ ann: Annotation) {
        guard ann.points.count >= 2 else { return }
        let color = NSColor(ann.color)
        color.setStroke(); color.setFill()

        let path = NSBezierPath()
        path.lineWidth = ann.lineWidth

        switch ann.tool {
        case .rectangle:
            path.appendRect(CGRect(from: ann.points[0], to: ann.points.last!))
            path.stroke()
        case .ellipse:
            path.appendOval(in: CGRect(from: ann.points[0], to: ann.points.last!))
            path.stroke()
        case .pen:
            path.move(to: ann.points[0])
            ann.points.dropFirst().forEach { path.line(to: $0) }
            path.stroke()
        case .arrow:
            drawArrow(from: ann.points[0], to: ann.points.last!,
                      lineWidth: ann.lineWidth, color: color)
        case .text:
            (ann.text as NSString).draw(at: ann.points[0], withAttributes: [
                .foregroundColor: color,
                .font: NSFont.systemFont(ofSize: 18, weight: .bold)
            ])
        case .blur, .crop:
            break
        }
    }

    private func drawArrow(from: CGPoint, to: CGPoint, lineWidth: CGFloat, color: NSColor) {
        let path = NSBezierPath()
        path.lineWidth = lineWidth
        color.setStroke(); color.setFill()
        path.move(to: from); path.line(to: to); path.stroke()

        let angle = atan2(to.y - from.y, to.x - from.x)
        let len: CGFloat = max(lineWidth * 4, 14)
        let a: CGFloat = .pi / 6
        let head = NSBezierPath()
        head.move(to: to)
        head.line(to: CGPoint(x: to.x - len * cos(angle - a), y: to.y - len * sin(angle - a)))
        head.line(to: CGPoint(x: to.x - len * cos(angle + a), y: to.y - len * sin(angle + a)))
        head.close(); head.fill()
    }

    private func flipY(_ pt: CGPoint) -> CGPoint {
        CGPoint(x: pt.x, y: bounds.height - pt.y)
    }
}

// MARK: - Helpers

private extension CGRect {
    init(from a: CGPoint, to b: CGPoint) {
        self.init(x: min(a.x, b.x), y: min(a.y, b.y),
                  width: abs(b.x - a.x), height: abs(b.y - a.y))
    }
}
