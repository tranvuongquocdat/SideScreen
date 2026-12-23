import XCTest
@testable import SideScreen

final class TouchCoordinateMapperTests: XCTestCase {
    func testMatchingAspectRatioUsesFullFrame() {
        let rect = TouchCoordinateMapper.aspectFitContentRect(
            sourceSize: CGSize(width: 1920, height: 1200),
            frameSize: CGSize(width: 1920, height: 1200)
        )
        XCTAssertEqual(rect, TouchCoordinateMapper.fullFrame)

        let bounds = CGRect(x: 0, y: 0, width: 1920, height: 1200)
        let point = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.25,
            normalizedY: 0.75,
            contentRect: rect,
            displayBounds: bounds
        )
        XCTAssertEqual(point.x, 480, accuracy: 0.01)
        XCTAssertEqual(point.y, 900, accuracy: 0.01)
    }

    func testPillarboxedMirroredDisplayRemapsHorizontalBounds() {
        // 1470x956 built-in Liquid Retina mirrored into a 1920x1200 stream buffer.
        let bounds = CGRect(x: 0, y: 0, width: 1470, height: 956)
        let rect = TouchCoordinateMapper.aspectFitContentRect(
            sourceSize: bounds.size,
            frameSize: CGSize(width: 1920, height: 1200)
        )
        let expectedWidth = (1470.0 / 956.0) / (1920.0 / 1200.0)
        let expectedMargin = (1.0 - expectedWidth) / 2.0
        XCTAssertEqual(rect.origin.x, expectedMargin, accuracy: 0.0001)
        XCTAssertEqual(rect.origin.y, 0, accuracy: 0.0001)
        XCTAssertEqual(rect.width, expectedWidth, accuracy: 0.0001)
        XCTAssertEqual(rect.height, 1, accuracy: 0.0001)

        let leftEdge = TouchCoordinateMapper.mapToDisplay(
            normalizedX: Float(rect.minX),
            normalizedY: 0.5,
            contentRect: rect,
            displayBounds: bounds
        )
        let rightEdge = TouchCoordinateMapper.mapToDisplay(
            normalizedX: Float(rect.maxX),
            normalizedY: 0.5,
            contentRect: rect,
            displayBounds: bounds
        )
        let center = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.5,
            normalizedY: 0.5,
            contentRect: rect,
            displayBounds: bounds
        )
        let quarter = TouchCoordinateMapper.mapToDisplay(
            normalizedX: Float(rect.minX + rect.width * 0.25),
            normalizedY: 0.25,
            contentRect: rect,
            displayBounds: bounds
        )
        let leftBar = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.0,
            normalizedY: 0.5,
            contentRect: rect,
            displayBounds: bounds
        )
        let rightBar = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 1.0,
            normalizedY: 0.5,
            contentRect: rect,
            displayBounds: bounds
        )

        XCTAssertEqual(leftEdge.x, 0, accuracy: 0.01)
        XCTAssertEqual(rightEdge.x, 1470, accuracy: 0.01)
        XCTAssertEqual(center.x, 735, accuracy: 0.01)
        XCTAssertEqual(center.y, 478, accuracy: 0.01)
        XCTAssertEqual(quarter.x, 367.5, accuracy: 0.05)
        XCTAssertEqual(quarter.y, 239, accuracy: 0.05)
        XCTAssertEqual(leftBar.x, 0, accuracy: 0.01)
        XCTAssertEqual(rightBar.x, 1470, accuracy: 0.01)
    }

    func testLetterboxedDisplayRemapsVerticalBounds() {
        let bounds = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let rect = TouchCoordinateMapper.aspectFitContentRect(
            sourceSize: bounds.size,
            frameSize: CGSize(width: 1920, height: 1200)
        )
        XCTAssertEqual(rect.origin.x, 0, accuracy: 0.0001)
        XCTAssertEqual(rect.origin.y, 0.05, accuracy: 0.0001)
        XCTAssertEqual(rect.width, 1, accuracy: 0.0001)
        XCTAssertEqual(rect.height, 0.9, accuracy: 0.0001)

        let topEdge = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.5,
            normalizedY: 0.05,
            contentRect: rect,
            displayBounds: bounds
        )
        let bottomEdge = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.5,
            normalizedY: 0.95,
            contentRect: rect,
            displayBounds: bounds
        )
        let topBar = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.5,
            normalizedY: 0.0,
            contentRect: rect,
            displayBounds: bounds
        )
        let bottomBar = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.5,
            normalizedY: 1.0,
            contentRect: rect,
            displayBounds: bounds
        )

        XCTAssertEqual(topEdge.y, 0, accuracy: 0.01)
        XCTAssertEqual(bottomEdge.y, 1080, accuracy: 0.01)
        XCTAssertEqual(topBar.y, 0, accuracy: 0.01)
        XCTAssertEqual(bottomBar.y, 1080, accuracy: 0.01)
    }

    func testNonZeroAndNegativeDisplayOriginsArePreserved() {
        let rightDisplay = CGRect(x: 1470, y: 0, width: 1920, height: 1080)
        let leftDisplay = CGRect(x: -1920, y: 120, width: 1920, height: 1080)
        let rect = CGRect(x: 0, y: 0.05, width: 1, height: 0.9)

        let pRight = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.5,
            normalizedY: 0.05,
            contentRect: rect,
            displayBounds: rightDisplay
        )
        XCTAssertEqual(pRight.x, 2430, accuracy: 0.01)
        XCTAssertEqual(pRight.y, 0, accuracy: 0.01)

        let pLeft = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.0,
            normalizedY: 0.95,
            contentRect: rect,
            displayBounds: leftDisplay
        )
        XCTAssertEqual(pLeft.x, -1920, accuracy: 0.01)
        XCTAssertEqual(pLeft.y, 1200, accuracy: 0.01)
    }

    func testNormalizedContentRectFromMetadataScalesCorrectly() {
        let full1x = TouchCoordinateMapper.normalizedContentRect(
            contentRect: CGRect(x: 0, y: 0, width: 1920, height: 1200),
            scaleFactor: 1.0,
            bufferSize: CGSize(width: 1920, height: 1200)
        )
        XCTAssertEqual(full1x, TouchCoordinateMapper.fullFrame)

        let pillarboxed2x = TouchCoordinateMapper.normalizedContentRect(
            contentRect: CGRect(x: 18.75, y: 0, width: 922.5, height: 600),
            scaleFactor: 2.0,
            bufferSize: CGSize(width: 1920, height: 1200)
        )
        XCTAssertNotNil(pillarboxed2x)
        XCTAssertEqual(pillarboxed2x?.origin.x ?? -1, 37.5 / 1920.0, accuracy: 0.0001)
        XCTAssertEqual(pillarboxed2x?.origin.y ?? -1, 0, accuracy: 0.0001)
        XCTAssertEqual(pillarboxed2x?.width ?? -1, 1845.0 / 1920.0, accuracy: 0.0001)
        XCTAssertEqual(pillarboxed2x?.height ?? -1, 1, accuracy: 0.0001)
    }

    func testInvalidMetadataAndDegenerateSizesFallbackSafely() {
        XCTAssertNil(TouchCoordinateMapper.normalizedContentRect(
            contentRect: .zero,
            scaleFactor: 1.0,
            bufferSize: CGSize(width: 1920, height: 1200)
        ))
        XCTAssertNil(TouchCoordinateMapper.normalizedContentRect(
            contentRect: CGRect(x: 0, y: 0, width: 1920, height: 1200),
            scaleFactor: 0,
            bufferSize: CGSize(width: 1920, height: 1200)
        ))
        XCTAssertNil(TouchCoordinateMapper.normalizedContentRect(
            contentRect: CGRect(x: 0, y: 0, width: 3000, height: 1200),
            scaleFactor: 1.0,
            bufferSize: CGSize(width: 1920, height: 1200)
        ))

        XCTAssertEqual(
            TouchCoordinateMapper.aspectFitContentRect(sourceSize: .zero, frameSize: CGSize(width: 1920, height: 1200)),
            TouchCoordinateMapper.fullFrame
        )
        XCTAssertEqual(
            TouchCoordinateMapper.aspectFitContentRect(sourceSize: CGSize(width: 1470, height: 956), frameSize: .zero),
            TouchCoordinateMapper.fullFrame
        )

        let bounds = CGRect(x: 0, y: 0, width: 1470, height: 956)
        let mapped = TouchCoordinateMapper.mapToDisplay(
            normalizedX: 0.5,
            normalizedY: 0.5,
            contentRect: .zero,
            displayBounds: bounds
        )
        XCTAssertEqual(mapped.x, 735, accuracy: 0.01)
        XCTAssertEqual(mapped.y, 478, accuracy: 0.01)
    }
}
