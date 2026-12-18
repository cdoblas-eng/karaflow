// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import ImageIO
import UniformTypeIdentifiers

let message = FileHandle.standardInput.readDataToEndOfFile()
let generator = CIFilter.qrCodeGenerator()
generator.message = message
generator.correctionLevel = "M"

func encodePNG() -> Data? {
    guard !message.isEmpty, let code = generator.outputImage else { return nil }

    // Four white modules around the code, rendered at integer scale.
    let margin: CGFloat = 4
    let scale: CGFloat = 8
    let canvas = code.extent.insetBy(dx: -margin, dy: -margin)
    let background = CIImage(color: CIColor(red: 1, green: 1, blue: 1)).cropped(to: canvas)
    let composed = code.composited(over: background)
        .transformed(by: CGAffineTransform(translationX: -canvas.minX, y: -canvas.minY))
        .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    guard let image = CIContext()
        .createCGImage(composed, from: composed.extent) else {
        FileHandle.standardError.write(Data("Core Image no pudo renderizar el QR.\n".utf8))
        return nil
    }
    let bytes = NSMutableData()
    guard let output = CGImageDestinationCreateWithData(bytes, UTType.png.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(output, image, nil)
    guard CGImageDestinationFinalize(output) else { return nil }
    return bytes as Data
}

guard let png = encodePNG() else {
    FileHandle.standardError.write(Data("No se pudo generar el QR.\n".utf8))
    exit(1)
}
FileHandle.standardOutput.write(png)
