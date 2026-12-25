import Foundation

public struct CodeFenceMarker: Equatable, Sendable {
    public var lineRange: NSRange
    public var fenceChar: UInt16
    public var fenceLength: Int
    public var hasInfoString: Bool

    public init(lineRange: NSRange, fenceChar: UInt16, fenceLength: Int, hasInfoString: Bool) {
        self.lineRange = lineRange
        self.fenceChar = fenceChar
        self.fenceLength = fenceLength
        self.hasInfoString = hasInfoString
    }
}

public struct CodeFenceInterval: Equatable, Sendable {
    public let openingLineRange: NSRange
    public let closingLineRange: NSRange?
    public let bodyRange: NSRange
    public let fullRange: NSRange

    public init(
        openingLineRange: NSRange,
        closingLineRange: NSRange?,
        bodyRange: NSRange,
        fullRange: NSRange
    ) {
        self.openingLineRange = openingLineRange
        self.closingLineRange = closingLineRange
        self.bodyRange = bodyRange
        self.fullRange = fullRange
    }
}

public final class CodeFenceCache {
    public private(set) var markers: [CodeFenceMarker] = []
    public private(set) var intervals: [CodeFenceInterval] = []

    public init() {}

    public func reset(text: NSString) {
        markers.removeAll(keepingCapacity: true)
        scanFences(in: text, range: NSRange(location: 0, length: text.length))
        rebuildIntervals(documentLength: text.length)
    }

    public func update(
        text: NSString,
        preEditAffectedRange: NSRange,
        postEditAffectedRange: NSRange,
        changeInLength: Int
    ) -> NSRange? {
        let oldShiftedIntervals = shiftedIntervals(
            after: preEditAffectedRange,
            changeInLength: changeInLength,
            documentLength: text.length
        )

        let preEnd = NSMaxRange(preEditAffectedRange)
        var updatedMarkers: [CodeFenceMarker] = []
        updatedMarkers.reserveCapacity(markers.count + 2)

        for marker in markers {
            if NSMaxRange(marker.lineRange) <= preEditAffectedRange.location {
                updatedMarkers.append(marker)
            } else if marker.lineRange.location >= preEnd {
                var shifted = marker
                shifted.lineRange.location += changeInLength
                updatedMarkers.append(shifted)
            }
        }

        let newInRange = collectFences(in: text, range: postEditAffectedRange)
        updatedMarkers.append(contentsOf: newInRange)
        updatedMarkers.sort { $0.lineRange.location < $1.lineRange.location }
        markers = updatedMarkers

        rebuildIntervals(documentLength: text.length)

        if oldShiftedIntervals == intervals {
            return nil
        }

        return computeChangedSpan(
            oldIntervals: oldShiftedIntervals,
            newIntervals: intervals,
            fallback: postEditAffectedRange,
            documentLength: text.length
        )
    }

    public func isInsideCodeBody(lineRange: NSRange) -> Bool {
        let loc = lineRange.location
        var low = 0
        var high = intervals.count - 1
        while low <= high {
            let mid = (low + high) >> 1
            let interval = intervals[mid]
            if loc < interval.bodyRange.location {
                high = mid - 1
            } else if loc >= NSMaxRange(interval.bodyRange) {
                low = mid + 1
            } else {
                return true
            }
        }
        return false
    }

    public func isFenceDelimiter(lineRange: NSRange) -> Bool {
        let loc = lineRange.location
        var low = 0
        var high = markers.count - 1
        while low <= high {
            let mid = (low + high) >> 1
            let markerLoc = markers[mid].lineRange.location
            if loc < markerLoc {
                high = mid - 1
            } else if loc > markerLoc {
                low = mid + 1
            } else {
                return true
            }
        }
        return false
    }

    public static func detectFenceMarker(in text: NSString, lineRange: NSRange) -> CodeFenceMarker? {
        let end = trimLineEnd(in: text, range: lineRange)
        var idx = lineRange.location
        var leadingSpaces = 0
        while idx < end && leadingSpaces < 3 && text.character(at: idx) == 0x20 {
            idx += 1
            leadingSpaces += 1
        }
        guard idx < end else { return nil }
        let ch = text.character(at: idx)
        guard ch == 0x60 || ch == 0x7E else { return nil }

        var count = 0
        while idx < end && text.character(at: idx) == ch {
            idx += 1
            count += 1
        }
        guard count >= 3 else { return nil }

        var hasInfo = false
        while idx < end {
            let c = text.character(at: idx)
            if ch == 0x60 && c == 0x60 {
                return nil
            }
            if c != 0x20 && c != 0x09 {
                hasInfo = true
            }
            idx += 1
        }

        return CodeFenceMarker(
            lineRange: lineRange,
            fenceChar: ch,
            fenceLength: count,
            hasInfoString: hasInfo
        )
    }

    private func scanFences(in text: NSString, range: NSRange) {
        markers = collectFences(in: text, range: range)
    }

    private func collectFences(in text: NSString, range: NSRange) -> [CodeFenceMarker] {
        var result: [CodeFenceMarker] = []
        let limit = NSMaxRange(range)
        var pos = range.location
        while pos < limit {
            let lineRange = text.lineRange(for: NSRange(location: pos, length: 0))
            if let marker = Self.detectFenceMarker(in: text, lineRange: lineRange) {
                result.append(marker)
            }
            let nextPos = NSMaxRange(lineRange)
            if nextPos <= pos { break }
            pos = nextPos
        }
        return result
    }

    private func rebuildIntervals(documentLength: Int) {
        intervals.removeAll(keepingCapacity: true)
        var activeOpening: CodeFenceMarker?

        for marker in markers {
            if let opening = activeOpening {
                if marker.fenceChar == opening.fenceChar &&
                    marker.fenceLength >= opening.fenceLength &&
                    !marker.hasInfoString {
                    let bodyStart = NSMaxRange(opening.lineRange)
                    let bodyLength = max(0, marker.lineRange.location - bodyStart)
                    let fullEnd = NSMaxRange(marker.lineRange)
                    intervals.append(
                        CodeFenceInterval(
                            openingLineRange: opening.lineRange,
                            closingLineRange: marker.lineRange,
                            bodyRange: NSRange(location: bodyStart, length: bodyLength),
                            fullRange: NSRange(
                                location: opening.lineRange.location,
                                length: max(0, fullEnd - opening.lineRange.location)
                            )
                        )
                    )
                    activeOpening = nil
                }
            } else {
                activeOpening = marker
            }
        }

        if let opening = activeOpening {
            let bodyStart = NSMaxRange(opening.lineRange)
            let bodyLength = max(0, documentLength - bodyStart)
            intervals.append(
                CodeFenceInterval(
                    openingLineRange: opening.lineRange,
                    closingLineRange: nil,
                    bodyRange: NSRange(location: bodyStart, length: bodyLength),
                    fullRange: NSRange(
                        location: opening.lineRange.location,
                        length: max(0, documentLength - opening.lineRange.location)
                    )
                )
            )
        }
    }

    private func shiftedIntervals(
        after preRange: NSRange,
        changeInLength: Int,
        documentLength: Int
    ) -> [CodeFenceInterval] {
        let preStart = preRange.location
        let preEnd = NSMaxRange(preRange)

        func shift(_ r: NSRange) -> NSRange {
            if NSMaxRange(r) <= preStart {
                return r
            }
            if r.location >= preEnd {
                return NSRange(location: max(0, r.location + changeInLength), length: r.length)
            }
            let newEnd = max(r.location, min(documentLength, NSMaxRange(r) + changeInLength))
            return NSRange(location: min(r.location, documentLength), length: max(0, newEnd - min(r.location, documentLength)))
        }

        return intervals.map { interval in
            let open = shift(interval.openingLineRange)
            let close = interval.closingLineRange.map(shift)
            let bodyStart = NSMaxRange(open)
            let bodyEnd = close?.location ?? documentLength
            let fullEnd = close.map(NSMaxRange) ?? documentLength
            return CodeFenceInterval(
                openingLineRange: open,
                closingLineRange: close,
                bodyRange: NSRange(location: min(bodyStart, documentLength), length: max(0, bodyEnd - bodyStart)),
                fullRange: NSRange(location: open.location, length: max(0, fullEnd - open.location))
            )
        }
    }

    private func computeChangedSpan(
        oldIntervals: [CodeFenceInterval],
        newIntervals: [CodeFenceInterval],
        fallback: NSRange,
        documentLength: Int
    ) -> NSRange {
        var minLoc = fallback.location
        var maxEnd = NSMaxRange(fallback)

        var i = 0
        var j = 0
        while i < oldIntervals.count || j < newIntervals.count {
            if i < oldIntervals.count && j < newIntervals.count && oldIntervals[i] == newIntervals[j] {
                i += 1
                j += 1
                continue
            }
            if i < oldIntervals.count {
                minLoc = min(minLoc, oldIntervals[i].fullRange.location)
                maxEnd = max(maxEnd, NSMaxRange(oldIntervals[i].fullRange))
                i += 1
            }
            if j < newIntervals.count {
                minLoc = min(minLoc, newIntervals[j].fullRange.location)
                maxEnd = max(maxEnd, NSMaxRange(newIntervals[j].fullRange))
                j += 1
            }
        }

        let clampedLoc = max(0, min(minLoc, documentLength))
        let clampedEnd = max(clampedLoc, min(maxEnd, documentLength))
        return NSRange(location: clampedLoc, length: clampedEnd - clampedLoc)
    }

    static func trimLineEnd(in text: NSString, range: NSRange) -> Int {
        var end = NSMaxRange(range)
        while end > range.location {
            let ch = text.character(at: end - 1)
            if ch == 0x0A || ch == 0x0D {
                end -= 1
            } else {
                break
            }
        }
        return end
    }
}
