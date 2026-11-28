import Foundation

extension ContenuRecu {
    public enum ErreurSource: Error, Equatable, Sendable {
        case contenuNonPrisEnCharge
    }

    public init?(urlWeb: URL, origine: Origine) {
        guard let schema = urlWeb.scheme?.lowercased(), ["http", "https"].contains(schema),
            let hote = urlWeb.host(), !hote.isEmpty
        else { return nil }
        self.init(type: .url, contenu: Data(urlWeb.absoluteString.utf8), origine: origine)
    }

    public init?(texte: String, origine: Origine) {
        let valeur = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !valeur.isEmpty else { return nil }
        if valeur.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
            let url = URL(string: valeur), let lien = Self(urlWeb: url, origine: origine)
        {
            self = lien
        } else {
            self.init(type: .texte, contenu: Data(texte.utf8), origine: origine)
        }
    }

    /// Choisit le contenu d'un partage. Un lien l'emporte, sauf si un texte de plusieurs lignes
    /// l'accompagne : une note de l'app Notes partage son texte avec les liens qu'elle contient.
    /// `textesJoints` reçoit le texte porté par l'élément partagé lui-même.
    @MainActor
    public static func charger(
        _ fournisseurs: [NSItemProvider], textesJoints: [String] = [], origine: Origine
    ) async throws -> ContenuRecu {
        var derniereErreur: any Error = ErreurSource.contenuNonPrisEnCharge
        var lien: ContenuRecu?
        for fournisseur in fournisseurs where fournisseur.hasItemConformingToTypeIdentifier("public.url") {
            do {
                let url: URL = try await withCheckedThrowingContinuation { suite in
                    _ = fournisseur.loadObject(ofClass: URL.self) { url, erreur in
                        if let url {
                            suite.resume(returning: url)
                        } else {
                            suite.resume(throwing: erreur ?? ErreurSource.contenuNonPrisEnCharge)
                        }
                    }
                }
                lien = Self(urlWeb: url, origine: origine)
                if lien != nil { break }
            } catch {
                derniereErreur = error
            }
        }
        var textes: [ContenuRecu] = []
        // Du texte enrichi (RTF, HTML) se conforme à public.text mais ne doit pas être lu comme du texte brut.
        for fournisseur in fournisseurs {
            for type in ["public.plain-text", "public.text"]
            where type == "public.text"
                ? fournisseur.registeredTypeIdentifiers.contains(type)
                : fournisseur.hasItemConformingToTypeIdentifier(type)
            {
                do {
                    let donnees: Data = try await withCheckedThrowingContinuation { suite in
                        _ = fournisseur.loadDataRepresentation(forTypeIdentifier: type) { donnees, erreur in
                            if let donnees {
                                suite.resume(returning: donnees)
                            } else {
                                suite.resume(throwing: erreur ?? ErreurSource.contenuNonPrisEnCharge)
                            }
                        }
                    }
                    if let texte = try decoderTexte(donnees),
                        let contenu = Self(texte: nettoyerTexte(texte), origine: origine)
                    {
                        textes.append(contenu)
                        break
                    }
                } catch {
                    derniereErreur = error
                }
            }
        }
        textes += textesJoints.compactMap { Self(texte: nettoyerTexte($0), origine: origine) }
        let lienRetenu = lien ?? textes.first { $0.type == .url }
        let note = textes.filter { $0.type == .texte && (lienRetenu == nil || nombreDeLignes($0) > 1) }
            .max { $0.contenu.count < $1.contenu.count }
        if let contenu = note ?? lienRetenu { return contenu }
        throw derniereErreur
    }

    /// Retire les marques d'objets joints de Notes et unifie les fins de ligne.
    static func nettoyerTexte(_ texte: String) -> String {
        texte.replacingOccurrences(of: "\u{FFFC}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\u{2028}", with: "\n")
            .replacingOccurrences(of: "\u{2029}", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }

    private static func nombreDeLignes(_ contenu: ContenuRecu) -> Int {
        String(decoding: contenu.contenu, as: UTF8.self).split(whereSeparator: \.isNewline)
            .filter { !$0.allSatisfy(\.isWhitespace) }.count
    }

    private static func decoderTexte(_ donnees: Data) throws -> String? {
        // Safari peut fournir un NSString archivé pour une sélection de texte.
        if donnees.starts(with: "bplist00".utf8) {
            return try NSKeyedUnarchiver.unarchivedObject(ofClass: NSString.self, from: donnees) as String?
        }
        if donnees.starts(with: [0xFE, 0xFF]) || donnees.starts(with: [0xFF, 0xFE]) {
            return String(data: donnees, encoding: .utf16)
        }
        return String(data: donnees, encoding: .utf8)
    }
}
