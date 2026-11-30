import SwiftUI

struct ProfilePhoto: View {
    let profile: ProfileDetails
    var size: CGFloat = 72

    var body: some View {
        Group {
            if let photoURL = profile.photoURL, let url = URL(string: photoURL) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ProgressView()
                }
            } else {
                Text(profile.initials)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.brandGreen)
            }
        }
        .frame(width: size, height: size)
        .background(Color.sage.opacity(0.5))
        .clipShape(.circle)
        .accessibilityHidden(true)
    }
}

#Preview {
    ProfilePhoto(profile: .example)
}
