import SwiftUI

// Foto van een klus: een echte foto, het meegeleverde plaatje bij oude klussen (net als op web),
// of "Geen foto" met het icoon van de soort.
struct JobPhoto: View {
    let url: URL?
    let icon: String
    let maxPoints: CGFloat
    var showsLabel = false

    var body: some View {
        if let url, let banner = JobService.bannerName(for: url),
           let image = Bundle.main.path(forResource: banner, ofType: "png").flatMap(UIImage.init(contentsOfFile:)) {
            Image(uiImage: image).resizable().scaledToFill()
        } else if let url {
            JobImage(url: url, maxPoints: maxPoints) { placeholder }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Color.oat.overlay {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: maxPoints > 200 ? 48 : 30, weight: .light))
                if showsLabel { Text("Geen foto").font(.caption) }
            }
            .foregroundStyle(Color.coffee.opacity(0.45))
            .accessibilityHidden(true)
        }
    }
}

struct JobImage<Placeholder: View>: View {
    let url: URL
    let maxPoints: CGFloat
    @ViewBuilder var placeholder: Placeholder

    @Environment(\.displayScale) private var scale
    @State private var loaded: (request: ImageRequest, image: UIImage)?

    private var request: ImageRequest {
        ImageRequest(url: url, maxPixels: Int(maxPoints * scale))
    }

    var body: some View {
        let request = request
        Group {
            if let image = (loaded?.request == request ? loaded?.image : nil)
                ?? ImageService.shared.cachedImage(request) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .task(id: request) {
            guard loaded?.request != request else { return }
            let image = await ImageService.shared.image(request)
            guard !Task.isCancelled, let image else { return }
            loaded = (request, image)
        }
    }
}
