import SwiftUI

struct TyreStatusStrip: View {
    let readings: [TyreReading]
    var embedded = false
    @Environment(\.appAccent) private var themeAccent
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage("chery.tyrePressureUnit") private var unitRaw = TyrePressureUnit.bar.rawValue

    private var unit: TyrePressureUnit { TyrePressureUnit(rawValue: unitRaw) ?? .bar }

    private var columns: [GridItem] {
        let count = dynamicType.isAccessibilitySize ? 2 : 4
        return Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Array(readings.enumerated()), id: \.element.id) { index, tyre in
                TyreStatusCell(
                    tyre: tyre,
                    unit: unit,
                    isLast: index >= readings.count - 1,
                    compact: dynamicType.isAccessibilitySize,
                    accent: themeAccent
                )
            }
        }
        .padding(.vertical, embedded ? 0 : 12)
        .background(
            .white.opacity(embedded ? 0 : 0.055),
            in: RoundedRectangle(cornerRadius: 18)
        )
    }
}

private struct TyreStatusCell: View {
    let tyre: TyreReading
    let unit: TyrePressureUnit
    let isLast: Bool
    let compact: Bool
    let accent: Color

    private var valueColor: Color {
        if tyre.warning == true { return .orange }
        if tyre.pressureKPa == nil { return .secondary }
        return accent
    }

    private var accessibilityText: String {
        tyre.title + "胎压 " + tyre.pressureText(unit: unit) + " " + unit.rawValue + "，胎温 " + tyre.temperatureText
    }

    var body: some View {
        VStack(spacing: 4) {
            topRow
            valueRow
        }
        .padding(.horizontal, 10)
        .overlay(alignment: .trailing) {
            if !isLast && !compact {
                Rectangle()
                    .fill(.white.opacity(0.10))
                    .frame(width: 1, height: 28)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var topRow: some View {
        HStack(spacing: 3) {
            Text(tyre.title).foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(tyre.temperatureText).foregroundStyle(.secondary)
        }
        .font(compact ? .caption : .system(size: 9))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var valueRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(tyre.pressureText(unit: unit))
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(unit.rawValue)
                .font(.system(size: 8))
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .foregroundStyle(valueColor)
    }
}
