import SwiftUI

/// "O aplikaci": version, data sources and third-party attributions (DiceBear avatars, rules).
struct AboutSection: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        Section {
            LabeledContent("Verze", value: version)
            Text("Florbal Organizer pomáhá organizovat amatérský florbal: soupiska, vyrovnané týmy, zápis zápasů, statistiky a turnaje. Všechna data zůstávají jen v tomto zařízení.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } header: {
            Text("O aplikaci")
        }

        Section {
            Text("Avatary hráčů a loga týmů generuje služba DiceBear (dicebear.com). Použité styly:")
                .font(.footnote)
            ForEach(AvatarStyle.allCases) { style in
                Text(style.attribution)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Link(destination: URL(string: "https://www.dicebear.com/licenses/")!) {
                Label("Licence stylů DiceBear", systemImage: "arrow.up.right.square")
            }
            Link(destination: URL(string: "https://www.dicebear.com")!) {
                Label("dicebear.com", systemImage: "arrow.up.right.square")
            }
        } header: {
            Text("Atribuce")
        } footer: {
            Text("Pravidla a tipy jsou vlastní zjednodušené shrnutí. Oficiální pravidla vydává Český florbal a Mezinárodní florbalová federace (IFF).")
        }
    }
}
