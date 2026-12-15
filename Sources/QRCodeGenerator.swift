import AppKit
import CoreImage
import Foundation

enum QRCodeGenerator {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Generates a crisp, Retina-ready QR code `NSImage` with a quiet zone for reliable scanning.
    static func generate(from string: String, pointSize: CGFloat = 180, scaleFactor: CGFloat = 2.0) -> NSImage? {
        guard let data = string.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else {
            return nil
        }

        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")

        guard let outputImage = filter.outputImage else {
            return nil
        }

        let extent = outputImage.extent.integral
        guard extent.width > 0, extent.height > 0 else {
            return nil
        }

        let targetPixels = max(64, Int((pointSize * scaleFactor).rounded()))
        let quietZoneModules: CGFloat = 2
        let totalModules = extent.width + quietZoneModules * 2
        let modulePixels = max(1, floor(CGFloat(targetPixels) / totalModules))
        let scaledQRWidth = extent.width * modulePixels
        let canvasPixels = Int((scaledQRWidth + quietZoneModules * 2 * modulePixels).rounded())

        guard let baseCGImage = ciContext.createCGImage(outputImage, from: extent) else {
            return nil
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let cgContext = CGContext(
            data: nil,
            width: canvasPixels,
            height: canvasPixels,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        // Fill crisp white background (quiet zone for dark-mode popover compatibility)
        cgContext.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        cgContext.fill(CGRect(x: 0, y: 0, width: canvasPixels, height: canvasPixels))

        // Nearest-neighbor scaling so QR modules stay razor-sharp
        cgContext.interpolationQuality = .none
        let inset = quietZoneModules * modulePixels
        let drawRect = CGRect(x: inset, y: inset, width: scaledQRWidth, height: scaledQRWidth)
        cgContext.draw(baseCGImage, in: drawRect)

        guard let finalCGImage = cgContext.makeImage() else {
            return nil
        }

        return NSImage(cgImage: finalCGImage, size: NSSize(width: pointSize, height: pointSize))
    }
}
