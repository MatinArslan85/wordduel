import SwiftUI

struct LegalView: View {
    var body: some View {
        List {
            NavigationLink(L("legal.privacy")) { doc(L("legal.privacy"), Legal.privacy) }
            NavigationLink(L("legal.terms")) { doc(L("legal.terms"), Legal.terms) }
            if let u = Legal.privacyURL { Link(L("legal.privacy") + " ↗", destination: u) }
            if let u = Legal.termsURL { Link(L("legal.terms") + " ↗", destination: u) }
        }
        .navigationTitle(L("legal.title")).navigationBarTitleDisplayMode(.inline)
    }

    private func doc(_ title: String, _ text: String) -> some View {
        ScrollView { Text(text).font(.callout).frame(maxWidth: .infinity, alignment: .leading).padding(16).contentWidth() }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

/// Terms of Use and Privacy Policy links required next to a subscription offer.
struct LegalLinks: View {
    var body: some View {
        HStack(spacing: 16) {
            NavigationLink(L("legal.terms")) { ScrollView { Text(Legal.terms).font(.callout).padding(16).contentWidth() }.navigationTitle(L("legal.terms")) }
            NavigationLink(L("legal.privacy")) { ScrollView { Text(Legal.privacy).font(.callout).padding(16).contentWidth() }.navigationTitle(L("legal.privacy")) }
        }
        .font(.footnote.weight(.semibold))
    }
}
