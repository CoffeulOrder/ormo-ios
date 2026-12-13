import SwiftUI
import UniformTypeIdentifiers

// Figma "4.3.6 영수증" — GET /orders/{orderId}/receipt로 실제 주문·결제·사업자 정보를 받아 보여준다.
struct ReceiptView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var viewModel: ReceiptViewModel
    @State private var exportDocument: ReceiptImageDocument?
    @State private var isExporting = false
    @State private var showExportError = false

    init(orderId: Int, viewModel: ReceiptViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? ReceiptViewModel(orderId: orderId))
    }

    var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
            switch viewModel.loadState {
            case .loading:
                SkeletonLoadingView()
            case .failed(let message):
                errorView(message)
            case .loaded:
                if let receipt = viewModel.receipt {
                    ScrollView {
                        ReceiptContent(receipt: receipt)
                    }
                }
            }
        }
        .background(Colors.backgroundDefault.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentTypes: [.png],
            defaultFilename: viewModel.receipt.map { "ORMO-영수증-\($0.orderId)" },
            onCompletion: { result in
                exportDocument = nil
                if case .failure = result { showExportError = true }
            },
            onCancellation: { exportDocument = nil }
        )
        .alert("영수증을 저장하지 못했어요", isPresented: $showExportError) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("다시 시도해주세요")
        }
    }

    private var topNavigationBar: some View {
        ZStack {
            Text("영수증")
                .typography(Typography.bodyLgSemibold)
                .foregroundStyle(Colors.textStrong)

            HStack(spacing: 0) {
                Button(action: { dismiss() }) {
                    Image(.closeIconSolid)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: downloadTapped) {
                    Image(.downloadIcon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.loadState != .loaded || viewModel.receipt == nil || isExporting)
                .accessibilityLabel("영수증 저장")
            }
        }
        .padding(.horizontal, Spacing.spacing8)
        .frame(height: 56)
        .background(Colors.backgroundDefault)
    }

    private func errorView(_ message: String) -> some View {
        ResultView(
            icon: .alertCircleLargeIcon,
            title: "영수증을 불러오지 못했어요",
            message: message,
            buttonTitle: "다시 시도",
            action: { Task { await viewModel.load() } }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func downloadTapped() {
        guard viewModel.loadState == .loaded, let receipt = viewModel.receipt else { return }

        do {
            exportDocument = try ReceiptImageDocument.render(receipt: receipt, colorScheme: colorScheme)
            isExporting = true
        } catch {
            showExportError = true
        }
    }
}

struct ReceiptContent: View {
    let receipt: Receipt

    private static let approvalDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd HH:mm"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            receiptHeader(receipt)
                .padding(.bottom, Spacing.spacing24)

            Rectangle()
                .fill(Colors.fillNeutral)
                .frame(height: 2)

            itemTableRow("메뉴명", "단가", "수량", "금액", font: Typography.bodySmMedium, color: Colors.textSecondary)
                .padding(.vertical, Spacing.spacing12)

            thinDivider

            itemsSection(receipt.items)
                .padding(.vertical, Spacing.spacing16)

            thinDivider

            totalsSection(receipt)
                .padding(.vertical, Spacing.spacing16)

            thinDivider

            VStack(alignment: .leading, spacing: Spacing.spacing8) {
                receiptRow("결제 수단", receipt.payment.methodLabel)
                receiptRow("카드 번호", receipt.payment.maskedCardNumber ?? "")
                receiptRow("할부", receipt.payment.installmentLabel)
                receiptRow("승인 번호", receipt.payment.approvalNumber ?? "")
                receiptRow("승인 일시", receipt.payment.approvedAt.map { Self.approvalDateFormatter.string(from: $0) } ?? "")
            }
            .padding(.vertical, Spacing.spacing16)

            thinDivider

            VStack(alignment: .leading, spacing: Spacing.spacing8) {
                receiptRow("상호", receipt.seller?.businessName ?? "")
                receiptRow("대표자", receipt.seller?.representativeName ?? "")
                receiptRow("사업자등록번호", receipt.seller?.businessRegistrationNumber ?? "")
                receiptRow("대표 번호", receipt.seller?.phone ?? "")
                receiptRow("주소", receipt.seller?.address ?? "")
            }
            .padding(.vertical, Spacing.spacing16)
        }
        .padding(.horizontal, Spacing.spacing20)
        .padding(.top, Spacing.spacing24)
        .padding(.bottom, Spacing.spacing40)
    }

    private func receiptHeader(_ receipt: Receipt) -> some View {
        VStack(alignment: .leading, spacing: Spacing.spacing8) {
            Text(receipt.storeName)
                .typography(Typography.bodyLgMedium)
                .foregroundStyle(Colors.textSecondary)

            HStack(spacing: Spacing.spacing4) {
                if let pickupNumber = receipt.pickupNumber {
                    Text("\(pickupNumber)번 |")
                }
                Text("\(receipt.paidAmount.formatted())원")
            }
            .typography(Typography.displayXsSemibold)
            .foregroundStyle(Colors.textPrimary)
        }
    }

    private func itemsSection(_ items: [ReceiptItem]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.spacing12) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: Spacing.spacing4) {
                    itemTableRow(
                        item.menuName,
                        item.unitPrice.formatted(),
                        "\(item.quantity)",
                        item.lineAmount.formatted(),
                        font: Typography.bodyMdRegular,
                        color: Colors.textPrimary,
                        nameFont: Typography.bodyMdSemibold
                    )
                    if !item.options.isEmpty {
                        Text(item.options.joined(separator: ", "))
                            .typography(Typography.bodySmRegular)
                            .foregroundStyle(Colors.textTertiary)
                    }
                }
            }
        }
    }

    private func itemTableRow(
        _ name: String,
        _ price: String,
        _ quantity: String,
        _ amount: String,
        font: TypographyStyle,
        color: Color,
        nameFont: TypographyStyle? = nil
    ) -> some View {
        HStack(spacing: Spacing.spacing8) {
            Text(LocalizedStringKey(name))
                .typography(nameFont ?? font)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(LocalizedStringKey(price))
                .frame(width: 64, alignment: .trailing)
            Text(LocalizedStringKey(quantity))
                .frame(width: 36, alignment: .center)
            Text(LocalizedStringKey(amount))
                .frame(width: 64, alignment: .trailing)
        }
        .typography(font)
        .foregroundStyle(color)
    }

    private func totalsSection(_ receipt: Receipt) -> some View {
        VStack(alignment: .leading, spacing: Spacing.spacing8) {
            totalRow("주문 금액", "\(receipt.subtotalAmount.formatted())")
            totalRow("할인 금액", "\(receipt.discountAmount.formatted())")
            totalRow("결제 금액", "\(receipt.paidAmount.formatted())", font: Typography.bodyMdBold, color: Colors.textPrimary)
                .padding(.top, Spacing.spacing8)
            if receipt.refundedAmount > 0 {
                totalRow("환불 누계", "\(receipt.refundedAmount.formatted())")
            }
            if let statusLabel = receipt.refundStatusLabel {
                receiptRow("환불 상태", statusLabel)
            }
        }
    }

    private func totalRow(_ label: String, _ amount: String, font: TypographyStyle = Typography.bodySmRegular, color: Color = Colors.textSecondary) -> some View {
        HStack(spacing: Spacing.spacing16) {
            Text(LocalizedStringKey(label))
            Text(amount)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .typography(font)
        .foregroundStyle(color)
    }

    // 간편결제 등으로 카드 번호·할부·승인 번호처럼 서버가 값을 안 내려주는 항목은
    // 빈 줄 대신 "-"로 보여준다.
    private func receiptRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.spacing16) {
            Text(LocalizedStringKey(label))
                .typography(Typography.bodySmRegular)
                .foregroundStyle(Colors.textTertiary)
                .fixedSize()
            Text(hangulWrapping: value.isEmpty ? "-" : value)
                .typography(Typography.bodySmMedium)
                .foregroundStyle(Colors.textPrimary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 188, alignment: .trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var thinDivider: some View {
        Rectangle()
            .fill(Colors.borderDefault)
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }

}

#Preview {
    ReceiptView(orderId: 1)
}
