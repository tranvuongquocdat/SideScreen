import CoreGraphics

enum TouchCoordinateMapper {
    static let fullFrame = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// Normalized `[0, 1]` rect occupied by `sourceSize` when aspect-fit
    /// centered inside `frameSize` (e.g. a mirrored 1470x956 display inside a
    /// 1920x1200 stream buffer leaves pillarboxes on the left and right).
    static func aspectFitContentRect(sourceSize: CGSize, frameSize: CGSize) -> CGRect {
        guard sourceSize.width > 0, sourceSize.height > 0,
              frameSize.width > 0, frameSize.height > 0 else {
            return fullFrame
        }
        let sourceAspect = sourceSize.width / sourceSize.height
        let frameAspect = frameSize.width / frameSize.height
        guard abs(sourceAspect - frameAspect) >= 1e-4 else {
            return fullFrame
        }
        if sourceAspect < frameAspect {
            let activeWidth = sourceAspect / frameAspect
            return CGRect(x: (1 - activeWidth) / 2, y: 0, width: activeWidth, height: 1)
        }
        let activeHeight = frameAspect / sourceAspect
        return CGRect(x: 0, y: (1 - activeHeight) / 2, width: 1, height: activeHeight)
    }

    /// Converts `SCStreamFrameInfo.contentRect` (in points in surface
    /// coordinates) to a normalized `[0, 1]` rect within `bufferSize` pixels.
    /// Returns `nil` when metadata is missing, degenerate, or out of bounds.
    static func normalizedContentRect(
        contentRect: CGRect,
        scaleFactor: CGFloat,
        bufferSize: CGSize
    ) -> CGRect? {
        guard scaleFactor > 0,
              bufferSize.width > 0, bufferSize.height > 0,
              contentRect.width > 0, contentRect.height > 0 else {
            return nil
        }
        let rawMinX = contentRect.origin.x * scaleFactor / bufferSize.width
        let rawMinY = contentRect.origin.y * scaleFactor / bufferSize.height
        let rawMaxX = (contentRect.origin.x + contentRect.width) * scaleFactor / bufferSize.width
        let rawMaxY = (contentRect.origin.y + contentRect.height) * scaleFactor / bufferSize.height
        let tolerance: CGFloat = 0.002
        guard rawMinX >= -tolerance, rawMinY >= -tolerance,
              rawMaxX <= 1 + tolerance, rawMaxY <= 1 + tolerance else {
            return nil
        }
        let minX = min(max(rawMinX, 0), 1)
        let minY = min(max(rawMinY, 0), 1)
        let maxX = min(max(rawMaxX, 0), 1)
        let maxY = min(max(rawMaxY, 0), 1)
        guard maxX > minX, maxY > minY else {
            return nil
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Maps normalized client touch coordinates over the full streamed frame
    /// onto `displayBounds`, excluding any letterbox or pillarbox padding
    /// outside `contentRect`. Touches on the padding clamp to the nearest edge.
    static func mapToDisplay(
        normalizedX: Float,
        normalizedY: Float,
        contentRect: CGRect,
        displayBounds: CGRect
    ) -> CGPoint {
        let rect = (contentRect.width > 0 && contentRect.height > 0) ? contentRect : fullFrame
        let nx = min(max((CGFloat(normalizedX) - rect.origin.x) / rect.width, 0), 1)
        let ny = min(max((CGFloat(normalizedY) - rect.origin.y) / rect.height, 0), 1)
        return CGPoint(
            x: displayBounds.origin.x + nx * displayBounds.width,
            y: displayBounds.origin.y + ny * displayBounds.height
        )
    }
}
