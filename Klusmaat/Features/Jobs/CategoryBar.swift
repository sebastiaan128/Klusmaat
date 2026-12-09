import SwiftUI

// Soorten klussen op Zoeken, met het aantal klussen per soort (net als de keuzelijst op web).
struct CategoryBar: View {
    @Binding var selected: JobType?
    var count: (JobType?) -> Int = { _ in 0 }
    @Namespace private var underline

    private let types: [JobType?] = [nil] + JobType.allCases

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                HStack(spacing: 22) {
                    ForEach(types, id: \.self) { type in
                        Button {
                            withAnimation(.snappy) { selected = type }
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: type?.icon ?? "square.grid.2x2")
                                    .font(.title3)
                                Text("\(type?.shortLabel ?? "Alles") (\(count(type)))")
                                    .font(.caption)
                                    .monospacedDigit()
                                if selected == type {
                                    Rectangle()
                                        .fill(Color.textPrimary)
                                        .frame(height: 2)
                                        .matchedGeometryEffect(id: "underline", in: underline)
                                } else {
                                    Color.clear.frame(height: 2)
                                }
                            }
                            .foregroundStyle(selected == type ? Color.textPrimary : Color.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(type?.label ?? "Alle soorten"), \(jobsLabel(count(type)))")
                        .accessibilityAddTraits(selected == type ? .isSelected : [])
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
            .scrollIndicators(.hidden)

            Divider()
        }
    }
}

#Preview {
    @Previewable @State var selected: JobType?
    CategoryBar(selected: $selected)
}
