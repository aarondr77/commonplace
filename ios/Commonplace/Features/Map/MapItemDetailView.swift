import SwiftUI

struct MapItemDetailView: View {
    let annotation: AnyMapAnnotation

    var body: some View {
        NavigationStack {
            ScrollView {
                switch annotation.kind {
                case .photo:  if let p = annotation.photo { PhotoDetail(photo: p) }
                case .review: if let r = annotation.review { ReviewDetail(review: r) }
                case .song:   if let s = annotation.song { SongDetail(song: s) }
                }
            }
            .navigationTitle(annotation.title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct PhotoDetail: View {
    let photo: PhotoItem
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let url = ContentService.publicPhotoURL(path: photo.imagePath) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Rectangle().fill(.quaternary).frame(height: 240).overlay(ProgressView())
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            AuthorLine(name: photo.authorName, date: photo.createdAt)
            if let caption = photo.caption, !caption.isEmpty {
                Text(caption).font(.body)
            }
            if let place = photo.placeName, !place.isEmpty {
                Label(place, systemImage: "mappin").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}

private struct ReviewDetail: View {
    let review: ReviewItem
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(review.placeName).font(.title2.bold())
            StarRow(rating: review.rating)
            AuthorLine(name: review.authorName, date: review.createdAt)
            if let body = review.body, !body.isEmpty {
                Text(body).font(.body)
            }
        }
        .padding()
    }
}

private struct SongDetail: View {
    let song: SongDropItem
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                if let art = song.artworkURL, let url = URL(string: art) {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: {
                        Rectangle().fill(.quaternary)
                    }
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Image(systemName: "music.note")
                        .font(.largeTitle).frame(width: 88, height: 88)
                        .background(.purple.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(song.songTitle).font(.title3.bold())
                    Text(song.songArtist).foregroundStyle(.secondary)
                }
            }
            AuthorLine(name: song.authorName, date: song.createdAt)
            if let message = song.message, !message.isEmpty {
                Text("“\(message)”").font(.body).italic()
            }
            if let link = song.songURL, let url = URL(string: link) {
                Link(destination: url) {
                    Label("Open in Music", systemImage: "play.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding()
    }
}

struct StarRow: View {
    let rating: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: i <= rating ? "star.fill" : "star")
                    .foregroundStyle(.orange)
            }
        }
    }
}

private struct AuthorLine: View {
    let name: String
    let date: Date
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "person.crop.circle.fill").foregroundStyle(.secondary)
            Text(name).font(.subheadline.bold())
            Text("· \(date.formatted(.relative(presentation: .named)))")
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }
}
