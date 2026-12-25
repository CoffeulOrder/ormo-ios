import SwiftUI

// Figma Checkbox 컴포넌트(Circle 모양, 0개 이상 선택·온오프 겸용) 공통 구현.
// On: Fill/Brand 원 + 흰 체크. Off: 배경 없음 + Icon/Quaternary 테두리·체크 — 체크 표시는
// 항상 보이고 배경·아이콘 색으로만 선택 여부를 구분한다. 비활성 On은 Neutral Weak 배경.
struct Checkbox: View {
    let isSelected: Bool
    var isEnabled: Bool = true
    var size: CGFloat = 20

    var body: some View {
        Circle()
            .fill(fillColor)
            .overlay {
                if !isSelected {
                    Circle()
                        .strokeBorder(Colors.iconQuaternary, lineWidth: 2)
                }
            }
            .overlay {
                Image(.checkboxMark)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(isSelected ? Colors.textOnFill : Colors.iconQuaternary)
                    .frame(width: size * 16 / 20, height: size * 16 / 20)
            }
            .frame(width: size, height: size)
            .keyframeAnimator(initialValue: CGFloat(1), trigger: isSelected) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(1.25, duration: 0.1)
                    CubicKeyframe(1.0, duration: 0.15)
                }
            }
    }

    private var fillColor: Color {
        if isSelected { return isEnabled ? Colors.fillBrand : Colors.fillNeutralWeak }
        return Color.clear
    }
}

#Preview {
    VStack(spacing: Spacing.spacing16) {
        Checkbox(isSelected: false)
        Checkbox(isSelected: true)
        Checkbox(isSelected: false, isEnabled: false)
    }
    .padding()
}
