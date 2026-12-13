import SwiftUI

// Figma Checkbox 컴포넌트(Circle 모양, 0개 이상 선택·온오프 겸용) 공통 구현.
// On: Fill/Brand 원 + 흰 체크. Off(활성): Fill/Neutral 원 + 흰 체크 — 체크 표시는 항상
// 보이고 배경색으로만 선택 여부를 구분한다. 비활성이면 On은 Neutral Weak 배경, Off는
// 테두리만(Border/Default)으로 바뀐다.
struct Checkbox: View {
    let isSelected: Bool
    var isEnabled: Bool = true
    var size: CGFloat = 20

    var body: some View {
        Circle()
            .fill(fillColor)
            .overlay {
                if !isSelected && !isEnabled {
                    Circle()
                        .strokeBorder(Colors.borderDefault, lineWidth: 2)
                }
            }
            .overlay {
                if isSelected || isEnabled {
                    Image(.checkboxMark)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Colors.textOnFill)
                        .frame(width: size * 16 / 20, height: size * 16 / 20)
                }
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
        return isEnabled ? Colors.fillNeutral : Color.clear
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
