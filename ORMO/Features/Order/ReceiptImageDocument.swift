import SwiftUI
import UniformTypeIdentifiers

nonisolated struct ReceiptImageDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.png]

    let imageData: Data

    private init(imageData: Data) {
        self.imageData = imageData
    }

    init(configuration: ReadConfiguration) throws {
        guard let imageData = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.init(imageData: imageData)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: imageData)
    }

    @MainActor
    static func render(receipt: Receipt, colorScheme: ColorScheme) throws -> Self {
        let renderer = ImageRenderer(
            content: ReceiptContent(receipt: receipt)
                .frame(width: 390)
                .fixedSize(horizontal: false, vertical: true)
                .background(Colors.backgroundDefault)
                .environment(\.colorScheme, colorScheme)
        )
        renderer.scale = 2

        guard let imageData = renderer.uiImage?.pngData() else {
            throw CocoaError(.fileWriteUnknown)
        }
        return Self(imageData: imageData)
    }
}
