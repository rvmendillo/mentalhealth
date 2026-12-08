import SwiftUI
import RenewedMindKit

/// Daily spoken affirmations, like a short audiobook.
struct AudioPlaylistView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var speaker: AffirmationSpeaker
    @State private var count = 8
    @State private var includeVerses = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let playlist = speaker.playlist {
                    nowPlaying(playlist)
                }
                Text("Listen each day — on a walk, in the car, or as you fall asleep. Every affirmation names Christ as the source of strength and is followed by its verse.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ForEach(AffirmationPlaylist.Kind.allCases) { kind in
                    let playlist = AffirmationPlaylist.make(kind, count: count, includeVerses: includeVerses, library: model.library)
                    Button {
                        speaker.rate = speakerRate
                        speaker.play(playlist)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: kind.symbol)
                                .font(.title3)
                                .foregroundStyle(Palette.teal)
                                .frame(width: 40, height: 40)
                                .background(Palette.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(kind.title).font(.headline).foregroundStyle(.primary)
                                Text("\(playlist.items.filter { $0.kind == .affirmation }.count) affirmations · about \(Int((playlist.estimatedDuration / 60).rounded())) min")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: speaker.playlist?.kind == kind && speaker.isPlaying ? "speaker.wave.2.fill" : "play.circle.fill")
                                .font(.title2)
                                .foregroundStyle(Palette.teal)
                        }
                        .padding(14)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("audio.playlist.\(kind.rawValue)")
                }
                Card {
                    SectionLabel(title: "Listening options", systemImage: "slider.horizontal.3")
                    Stepper("Affirmations: \(count)", value: $count, in: 4...15)
                    Toggle("Read each verse", isOn: $includeVerses)
                    VStack(alignment: .leading) {
                        Text("Speaking pace").font(.subheadline)
                        Picker("Speaking pace", selection: $pace) {
                            Text("Slow").tag(0)
                            Text("Calm").tag(1)
                            Text("Normal").tag(2)
                        }
                        .pickerStyle(.segmented)
                    }
                    Text("Audio keeps playing with the screen locked, and you can use your headphone or lock-screen controls.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .background(AppBackground())
        .navigationTitle("Daily audio")
    }

    @State private var pace = 1

    private var speakerRate: Float { [0.38, 0.45, 0.52][pace] }

    private func nowPlaying(_ playlist: AffirmationPlaylist) -> some View {
        Card {
            SectionLabel(title: "Now playing · \(playlist.kind.title)", systemImage: "waveform", color: Palette.gold)
            Text(speaker.currentItem?.display ?? "")
                .font(.system(.title3, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 90, alignment: .topLeading)
                .accessibilityIdentifier("audio.current")
            ProgressView(value: speaker.progress)
                .tint(Palette.teal)
            HStack {
                Spacer()
                Button { speaker.previous() } label: { Image(systemName: "backward.fill").font(.title2) }
                    .accessibilityLabel("Previous")
                Spacer()
                Button { speaker.togglePause() } label: {
                    Image(systemName: speaker.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 52))
                }
                .accessibilityLabel(speaker.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier("audio.toggle")
                Spacer()
                Button { speaker.next() } label: { Image(systemName: "forward.fill").font(.title2) }
                    .accessibilityLabel("Next")
                    .accessibilityIdentifier("audio.next")
                Spacer()
            }
            .foregroundStyle(Palette.teal)
            Button("Stop") { speaker.stop() }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("audio.stop")
        }
    }
}
