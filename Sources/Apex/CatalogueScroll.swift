import SwiftUI
import AppKit

@Observable final class ListPosition {
    var offset: CGFloat = 0
    @ObservationIgnored weak var scroll: NSScrollView?
    func revealTile(_ index: Int,stride: CGFloat) {
        guard let scroll else { return }
        let clip = scroll.contentView
        let start = CGFloat(index)*stride
        let peek = stride*0.32
        let x = min(start-peek,max(clip.bounds.minX,start+stride+peek-clip.bounds.width))
        clip.scroll(to:NSPoint(x:max(0,x),y:0))
        scroll.reflectScrolledClipView(clip)
        offset = clip.bounds.minX
    }
    func reveal(_ index: Int,height: CGFloat) {
        guard let scroll else { return }
        let clip = scroll.contentView, top = CGFloat(index)*height
        let y = max(0,min(top,max(clip.bounds.minY,top+height-clip.bounds.height)))
        clip.scroll(to:NSPoint(x:0,y:y))
        scroll.reflectScrolledClipView(clip)
        offset = clip.bounds.minY
    }
}

private final class CircuitScrollView: NSScrollView {
    override func scrollWheel(with event: NSEvent) {
        // Handle both axes directly so trackpads still pan with no visible scroller.
        let x = event.scrollingDeltaX, y = event.scrollingDeltaY
        let delta = (abs(x) >= abs(y) ? x : y) * (event.hasPreciseScrollingDeltas ? 1 : 36)
        contentView.scroll(to:NSPoint(x:contentView.bounds.minX-delta,y:0))
        reflectScrolledClipView(contentView)
    }
}

struct NativeList<Document: View>: NSViewRepresentable {
    let document: Document
    let size: CGSize
    let initialRow: Int
    let rowHeight: CGFloat
    let position: ListPosition

    var horizontal = false

    private func restoreSelection() {
        if horizontal { position.revealTile(initialRow,stride:rowHeight) }
        else { position.reveal(initialRow,height:rowHeight) }
    }

    final class Coordinator {
        var observation: NSObjectProtocol?
        var previousSize = CGSize.zero
        deinit { if let observation { NotificationCenter.default.removeObserver(observation) } }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = horizontal ? CircuitScrollView() : NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = !horizontal
        scroll.hasHorizontalScroller = false
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        let host = NSHostingView(rootView:document)
        host.sizingOptions = []
        host.frame = CGRect(origin:.zero,size:size)
        scroll.documentView = host
        position.scroll = scroll
        let clip = scroll.contentView
        let horizontalAxis = horizontal
        clip.postsBoundsChangedNotifications = true
        context.coordinator.observation = NotificationCenter.default.addObserver(
            forName:NSView.boundsDidChangeNotification,object:clip,queue:.main
        ) { [weak clip, weak position] _ in
            DispatchQueue.main.async {
                guard let clip, let position, position.scroll?.contentView === clip else { return }
                position.offset = horizontalAxis ? clip.bounds.minX : clip.bounds.minY
            }
        }
        DispatchQueue.main.async { [weak scroll] in
            if let scroll, position.scroll === scroll { restoreSelection() }
        }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView,context: Context) {
        guard let host = scroll.documentView as? NSHostingView<Document> else { return }
        host.rootView = document
        if host.frame.size != size { host.setFrameSize(size) }
        let clipSize = scroll.contentView.bounds.size
        if clipSize != context.coordinator.previousSize {
            context.coordinator.previousSize = clipSize
            DispatchQueue.main.async { [weak scroll] in
                if let scroll, position.scroll === scroll { restoreSelection() }
            }
        }
    }
}
