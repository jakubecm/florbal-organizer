import SpriteKit
import SwiftUI

/// Mini game: juggle a floorball on the stick. Best score is kept in UserDefaults.
struct MiniGameView: View {
    @AppStorage("minigame.best") private var best = 0
    @State private var game = JuggleGame()
    @State private var scene: JuggleScene?
    @State private var lastResultWasBest = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let scene {
                    SpriteView(scene: scene, options: [.ignoresSiblingOrder])
                        .ignoresSafeArea(edges: .bottom)
                }
                overlay
            }
            .onAppear { makeScene(size: proxy.size) }
        }
        .navigationTitle("Minihra")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onDisappear { scene?.isPaused = true }
    }

    private func makeScene(size: CGSize) {
        guard scene == nil else { return }
        let newScene = JuggleScene(size: size)
        newScene.scaleMode = .resizeFill
        newScene.game = game
        game.onGameOver = { score in
            lastResultWasBest = JuggleRules.isNewBest(score: score, best: best)
            if lastResultWasBest { best = score }
        }
        scene = newScene
    }

    @ViewBuilder
    private var overlay: some View {
        VStack {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(game.score)")
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("dotyků").font(.caption.weight(.semibold))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Label("\(best)", systemImage: "crown.fill").font(.headline)
                    Text("Úroveň \(game.level + 1)").font(.caption)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.3), radius: 4)
            .padding()
            .allowsHitTesting(false)

            if game.phase == .ready {
                // Near the top so it never covers the ball or the stick.
                Text("Táhni prstem hokejku a udrž míček ve vzduchu.\nKlepnutím začneš.")
                    .multilineTextAlignment(.center)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding()
                    .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
                    .allowsHitTesting(false)
            }

            Spacer()

            switch game.phase {
            case .ready, .playing:
                EmptyView()
            case .over:
                gameOverCard
                    .padding(.bottom, 160)
            }
        }
    }

    private var gameOverCard: some View {
        VStack(spacing: 12) {
            Text("Konec hry").font(.title2.bold())
            Text("\(game.score) \(touchesWord(game.score))")
                .font(.title3.monospacedDigit())
            if lastResultWasBest && game.score > 0 {
                Label("Nový rekord!", systemImage: "crown.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
            }
            Button {
                scene?.reset()
            } label: {
                Label("Hrát znovu", systemImage: "arrow.counterclockwise")
                    .font(.headline)
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
    }

    private func touchesWord(_ count: Int) -> String {
        switch count {
        case 1: "dotyk"
        case 2...4: "dotyky"
        default: "dotyků"
        }
    }
}
