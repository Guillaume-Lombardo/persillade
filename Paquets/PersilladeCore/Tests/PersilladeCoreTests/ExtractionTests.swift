import Foundation
import Testing

@testable import PersilladeCore

struct CasIngredient: Sendable {
    let ligne: String
    let nom: String
    let mesure: String?
    let unite: Unite?

    init(_ ligne: String, _ nom: String, _ mesure: String? = nil, _ unite: Unite? = nil) {
        self.ligne = ligne
        self.nom = nom
        self.mesure = mesure
        self.unite = unite
    }
}

@Test(arguments: [
    CasIngredient("  - 200g de farine  ", "farine", "200", .g),
    CasIngredient("farine : 200 g", "farine", "200", .g),
    CasIngredient("farine 200 gr", "farine", "200", .g),
    CasIngredient("huile d’olive : 1,25 litre", "huile d’olive", "1.25", .l),
    CasIngredient("1.5 dl de lait", "lait", "15", .cl),
    CasIngredient("un demi-décilitre d’eau", "eau", "5", .cl),
    CasIngredient("3 œufs", "œufs", "3", .piece),
    CasIngredient("3 œufs de ferme", "œufs de ferme", "3", .piece),
    CasIngredient("une douzaine d’œufs", "œufs", "12", .piece),
    CasIngredient("2 à 3 carottes", "carottes", "3", .piece),
    CasIngredient("2-3 grosses carottes", "grosses carottes", "3", .piece),
    CasIngredient("3–2 carottes", "carottes", "3", .piece),
    CasIngredient("deux à trois oignons", "oignons", "3", .piece),
    CasIngredient("1/2 kg de pommes (pelées)", "pommes (pelées)", "1/2", .kg),
    CasIngredient("½ kilo de pommes", "pommes", "1/2", .kg),
    CasIngredient("1 ½ c. à s. d’huile", "huile", "3/2", .cas),
    CasIngredient("1 1/2 càs d’huile", "huile", "3/2", .cas),
    CasIngredient("1½ CS de miel", "miel", "3/2", .cas),
    CasIngredient("2 cuillères à soupe de vinaigre", "vinaigre", "2", .cas),
    CasIngredient("2 c. à soupe de vinaigre", "vinaigre", "2", .cas),
    CasIngredient("2 cuillères à café de sucre", "sucre", "2", .cac),
    CasIngredient("2 c. à café de sucre", "sucre", "2", .cac),
    CasIngredient("¼cc de muscade", "muscade", "1/4", .cac),
    CasIngredient("1 c. à c. de poivre", "poivre", "1", .cac),
    CasIngredient("demi-gousse d’ail", "ail", "1/2", .autre("gousse")),
    CasIngredient("2 tranches de pain", "pain", "2", .autre("tranche")),
    CasIngredient("deux sachets de levure", "levure", "2", .autre("sachet")),
    CasIngredient("1 botte de radis", "radis", "1", .autre("botte")),
    CasIngredient("2 verres d’eau", "eau", "2", .autre("verre")),
    CasIngredient("1 boîte de tomates", "tomates", "1", .autre("boîte")),
    CasIngredient("3 brins de persil", "persil", "3", .autre("brin")),
    CasIngredient("deux pincées de cumin", "cumin", "2", .autre("pincée")),
    CasIngredient("une pincée de paprika", "paprika", "1", .autre("pincée")),
    CasIngredient("1 boîte (400 g) de tomates", "tomates (400 g)", "1", .autre("boîte")),
    CasIngredient("une pincée de sel", "sel"),
    CasIngredient("sel, au goût", "sel"),
    CasIngredient("QS de persil", "persil"),
])
func lignesIngredients(_ cas: CasIngredient) throws {
    let analyse = AnalyseIngredient.analyser(cas.ligne)
    #expect(analyse.nom == cas.nom)
    #expect(analyse.quantite == (try cas.mesure.map { try Quantite(texte: $0) }))
    #expect(analyse.unite == cas.unite)
    #expect(analyse.texteOrigine == cas.ligne)
    #expect(!analyse.ligneNonComprise)
    #expect(try analyse.valider().nom == cas.nom)
}

@Test func reconnaitLesAlternativesDoseesEtConserveLaCitation() throws {
    let ligne = "6 abricots ou 12 oreillons d'abricots au sirop ou ½ kg d’abricots surgelés"
    let ingredient = try AnalyseIngredient.analyser(ligne).valider()
    #expect(ingredient.nom == "abricots")
    #expect(ingredient.quantite == Quantite(6))
    #expect(ingredient.unite == .piece)
    #expect(ingredient.texteOrigine == ligne)
    #expect(
        ingredient.alternatives == [
            try AlternativeIngredient(nom: "oreillons d'abricots au sirop", quantite: Quantite(12), unite: .piece),
            try AlternativeIngredient(nom: "abricots surgelés", quantite: Quantite(texte: "1/2"), unite: .kg),
        ])
}

@Test(arguments: ["200 g de chocolat noir ou au lait", "200 g de chocolat noir ou au lait."])
func laQuantiteDuChocolatVautPourLesDeuxChoix(ligne: String) throws {
    let ingredient = AnalyseIngredient.analyser(ligne)
    #expect(ingredient.nom == "chocolat noir")
    #expect(ingredient.quantite == Quantite(200))
    #expect(ingredient.texteOrigine == ligne)
    #expect(
        ingredient.alternatives == [
            try AlternativeIngredient(nom: "chocolat au lait", quantite: Quantite(200), unite: .g)
        ])
}

@Test(arguments: [
    ("sel ou poivre", "sel ou poivre"),
    ("1,6 kg pommes de terre bintje ou charlotte", "pommes de terre bintje ou charlotte"),
    ("200 g de beurre ou un peu d’huile", "beurre ou un peu d’huile"),
])
func conserveLesPrecisionsSansSecondeQuantite(ligne: String, nom: String) {
    let ingredient = AnalyseIngredient.analyser(ligne)
    #expect(ingredient.nom == nom)
    #expect(ingredient.alternatives.isEmpty)
}

@Test(arguments: [
    ["6 abricots", "12 oreillons d’abricots au sirop"],
    ["6 abricots", "6 abricots ou 12 oreillons d’abricots au sirop", "12 oreillons d’abricots au sirop"],
])
func regroupeLesCitationsAlternativesDuMoteur(citations: [String]) async throws {
    let texte = """
        Clafoutis maison
        Pour ce dessert, prenez 6 abricots ou 12 oreillons d’abricots au sirop.
        """
    let moteur = MoteurBouchon(.reponse { _ in PropositionExtraction(ingredients: citations) })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(texteRecu(texte), cible: .recette)
    let ingredients = try #require(resultat.recette?.ingredients)
    #expect(ingredients.map(\.nom) == ["abricots"])
    #expect(ingredients.first?.alternatives.first?.nom == "oreillons d’abricots au sirop")
}

@Test func leTexteColleRattacheUneAlternativeSurLaLigneSuivante() async throws {
    let texte = """
        Clafoutis maison
        Ingrédients :
        6 abricots
        ou 12 oreillons d’abricots au sirop
        150 g de sucre
        Préparation :
        Mélangez puis cuisez.
        """
    let resultat = try await Extracteur().extraire(texteRecu(texte), cible: .recette)
    let ingredients = try #require(resultat.recette?.ingredients)
    #expect(ingredients.map(\.nom) == ["abricots", "sucre"])
    #expect(ingredients.first?.alternatives.first?.quantite == Quantite(12))
}

@Test func laSaisieDArticleGardeLeLibelleComplet() {
    let article = AnalyseIngredient.analyserArticle("200 g de chocolat noir ou au lait")
    #expect(article.nom == "chocolat noir ou au lait")
    #expect(article.quantite == Quantite(200))
    #expect(article.alternatives.isEmpty)
}

@Test(arguments: [
    "200 g", "200 g de", "200 g ()", "½", "1/0 de farine", "0 g de farine", "-2 kg de farine", "QS", "3glevure",
])
func ingredientNonCompris(_ ligne: String) {
    let analyse = AnalyseIngredient.analyser(ligne)
    #expect(analyse.nom.isEmpty)
    #expect(analyse.texteOrigine == ligne)
    #expect(analyse.ligneNonComprise)
    #expect(throws: Ingredient.Erreur.nomVide) { try analyse.valider() }
}

private func fixture(_ nom: String, _ ext: String) throws -> String {
    let url = try #require(Bundle.module.url(forResource: nom, withExtension: ext, subdirectory: "Fixtures/Extraction"))
    return try String(contentsOf: url, encoding: .utf8)
}

private func texteRecu(_ texte: String, type: ContenuRecu.TypeContenu = .texte) -> ContenuRecu {
    ContenuRecu(type: type, contenu: Data(texte.utf8), origine: .pressePapiers)
}

private struct PageBouchon: TelechargeurPage {
    let reponse: @Sendable (URL) throws -> String
    func telecharger(_ url: URL) async throws -> String { try reponse(url) }
}

private actor MoteurBouchon: MoteurIA {
    enum Mode: Sendable {
        case reponse(@Sendable (String) -> PropositionExtraction)
        case erreur
        case indisponible
        case lent
    }

    let mode: Mode
    let budget: Int
    private(set) var morceaux: [String] = []
    private(set) var champs: ChampsRecette?
    private(set) var appelsBudget = 0
    private var debut: CheckedContinuation<Void, Never>?

    init(_ mode: Mode, budget: Int = 4_000) {
        self.mode = mode
        self.budget = budget
    }

    func budgetContexte(cible: CibleExtraction, champs: ChampsRecette) async throws -> Int {
        appelsBudget += 1
        self.champs = champs
        if case .indisponible = mode { throw CauseExtraction.iaIndisponible }
        return budget
    }

    func compterJetons(_ texte: String) async throws -> Int { texte.count }

    func extraire(_ texte: String, cible: CibleExtraction, champs: ChampsRecette) async throws -> PropositionExtraction
    {
        morceaux.append(texte)
        debut?.resume()
        debut = nil
        switch mode {
        case .reponse(let produire): return produire(texte)
        case .erreur, .indisponible: throw CauseExtraction.iaEnErreur
        case .lent:
            try await Task.sleep(for: .seconds(60))
            return PropositionExtraction()
        }
    }

    func attendrePremierMorceau() async {
        if morceaux.isEmpty {
            await withCheckedContinuation { debut = $0 }
        }
    }
}

@Test(arguments: [
    ("01-clafoutis", "Clafoutis du mercredi", 6, 4, 3),
    ("02-tartines", "Tartines aux fèves & au chèvre", 4, 4, 3),
    ("03-compote", "Compote pomme & coing", 5, 3, 2),
    ("04-creme", "Crème vanillée au four", 6, 4, 4),
    ("05-bouillon", "Bouillon du marché", 4, 4, 2),
    ("06-galette", "Galettes de pois chiches", 4, 4, 2),
    ("07-salade", "Salade tiède de lentilles", 4, 3, 2),
])
func corpusPages(nom: String, titre: String, portions: Int, ingredients: Int, etapes: Int) async throws {
    let html = try fixture(nom, "html")
    let client = PageBouchon { url in
        #expect(url.absoluteString == "https://recettes.example/fiche")
        return html
    }
    let moteur = MoteurBouchon(.erreur)
    let extracteur = Extracteur(telechargeur: client, moteurIA: moteur)
    let resultat = try await extracteur.extraire(
        texteRecu("https://recettes.example/fiche", type: .url), cible: .recette)
    #expect(resultat.statut == .complet)
    #expect(resultat.moteur == .structure)
    #expect(resultat.cause == nil)
    #expect(await moteur.appelsBudget == 0)
    let recette = try resultat.validerRecette()
    #expect(recette.titre == titre)
    #expect(recette.portions == portions)
    #expect(recette.ingredients.count == ingredients)
    #expect(recette.etapes.count == etapes)
    #expect(recette.urlSource?.host() == "recettes.example")
    #expect(recette.texteSource.contains(titre))
    #expect(!recette.texteSource.contains("conditions de vente"))
    #expect(!recette.texteSource.contains("<script"))
    if nom == "02-tartines" {
        #expect(recette.etapes == ["Écrasez les fèves.", "Ajoutez l’huile et le sel.", "Servez sur le pain grillé."])
        #expect(recette.ingredients[3].quantite == nil)
    }
}

@Test func texteLibreetEtapes() async throws {
    let contenu = texteRecu(try fixture("08-soupe", "txt"))
    let resultat = try await Extracteur().extraire(contenu, cible: .recette)
    #expect(resultat.statut == .complet)
    #expect(resultat.moteur == .structure)
    let recette = try resultat.validerRecette()
    #expect(recette.titre == "Soupe orange du dimanche")
    #expect(recette.portions == 5)
    #expect(recette.ingredients.map(\.nom) == ["carottes", "courge (avec la peau)", "bouillon", "sel"])
    #expect(recette.ingredients[0].texteOrigine == "- 2-3 carottes")
    #expect(recette.etapes.first == "Coupez la courge et les carottes.")
}

@Test func listeSansEnteteConserveTitreEtIngredientsNonDoses() async throws {
    let contenu = texteRecu("Cake\n2 œufs\nsel\n1. 200 g de farine\n2. Une fois la pâte lisse, incorporer le beurre.")
    let resultat = try await Extracteur().extraire(contenu, cible: .recette)
    #expect(resultat.statut == .complet)
    #expect(resultat.recette?.titre == "Cake")
    #expect(resultat.recette?.ingredients.map(\.nom) == ["œufs", "sel", "farine"])
    #expect(resultat.recette?.ingredients.first { $0.nom == "farine" }?.quantite == Quantite(200))
    #expect(resultat.recette?.ingredients.first { $0.nom == "farine" }?.texteOrigine == "1. 200 g de farine")
    #expect(resultat.recette?.etapes == ["Une fois la pâte lisse, incorporer le beurre."])
}

@Test func brouillonOCRConserveLaLigneIncomprise() async throws {
    let original = try fixture("11-ocr", "txt")
    let resultat = try await Extracteur().extraire(texteRecu(original), cible: .recette)
    #expect(resultat.statut == .partiel)
    #expect(resultat.cause == .iaIndisponible)
    #expect(resultat.texteSource == original)
    var brouillon = try #require(resultat.recette)
    #expect(brouillon.portions == 6)
    #expect(brouillon.ingredients.count == 4)
    #expect(brouillon.etapes.count == 2)
    #expect(brouillon.ingredients[1].ligneNonComprise)
    #expect(brouillon.ingredients[1].texteOrigine == "150 g")
    #expect(throws: Ingredient.Erreur.nomVide) { try resultat.validerRecette() }
    brouillon.ingredients[1].nom = "sucre"
    brouillon.ingredients[1].ligneNonComprise = false
    #expect(try brouillon.valider(texteSource: original).ingredients[1].nom == "sucre")
}

@Test func portionsSupposeesEtEtapesSansNotes() async throws {
    let resultat = try await Extracteur().extraire(texteRecu(fixture("12-fiche", "txt")), cible: .recette)
    #expect(resultat.statut == .complet)
    let recette = try #require(resultat.recette)
    #expect(recette.portionsSupposees)
    #expect(recette.portionsEffectives == 4)
    #expect(recette.ingredients.map(\.nom) == ["tomates", "ail", "huile d’olive"])
    #expect(recette.ingredients[1].quantite == (try Quantite(texte: "1/2")))
    #expect(recette.etapes == ["Couper les tomates en deux.", "Ajouter l’ail et enfourner."])
    #expect(try resultat.validerRecette().portions == 4)
}

@Test func titreAvantUnTiretCadratinEtLesPortions() async throws {
    let contenu = texteRecu("Nouilles au chou rouge — pour 3 personnes\n220 g de nouilles\nCuire les nouilles.")
    let resultat = try await Extracteur().extraire(contenu, cible: .recette)
    #expect(resultat.recette?.titre == "Nouilles au chou rouge")
    #expect(resultat.recette?.portions == 3)
}

@Test func recetteComposeeDepuisDesCitations() async throws {
    let original = try fixture("10-prose", "txt")
    let moteur = MoteurBouchon(
        .reponse { _ in
            PropositionExtraction(
                titre: "brioche à la fleur d’oranger", portions: "8 parts",
                ingredients: [
                    "350 g de farine", "un sachet de levure", "15 cl de lait tiède", "deux œufs", "50 g de beurre",
                ],
                etapes: ["on laisse lever la pâte près du four pendant deux heures."])
        })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(texteRecu(original), cible: .recette)
    #expect(resultat.statut == .complet)
    #expect(resultat.moteur == .embarque)
    #expect(resultat.texteSource == original)
    let recette = try resultat.validerRecette()
    #expect(recette.titre == "brioche à la fleur d’oranger")
    #expect(recette.portions == 8)
    #expect(recette.ingredients.map(\.nom) == ["farine", "levure", "lait tiède", "œufs"])
    #expect(recette.ingredients[2].unite == .cl)
}

@Test func iaCompleteLesChampsManquants() async throws {
    let original = "Tarte salée\n250 g de farine\nDans un bol, on pétrit la pâte."
    let moteur = MoteurBouchon(
        .reponse { _ in
            PropositionExtraction(
                titre: "Tarte", ingredients: ["250 g de farine"], etapes: ["on pétrit la pâte."])
        })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(texteRecu(original), cible: .recette)
    #expect(await moteur.champs == [.portions, .etapes])
    #expect(resultat.statut == .complet)
    #expect(resultat.recette?.titre == "Tarte salée")
    #expect(resultat.recette?.etapes == ["on pétrit la pâte."])
}

@Test func messageSansIACoupeSeulementUneListeCourte() async throws {
    let contenu = texteRecu(try fixture("09-whatsapp", "txt"))
    let moteur = MoteurBouchon(.indisponible)
    let resultat = try await Extracteur(moteurIA: moteur).extraire(contenu, cible: .message)
    #expect(resultat.statut == .partiel)
    #expect(resultat.moteur == .manuel)
    #expect(resultat.cause == .iaIndisponible)
    #expect(
        resultat.articles.map(\.nom) == [
            "Pour demain 🙂", "lait", "œufs", "pain de seigle", "pommes", "pommes de terre", "Merci !",
        ])
    #expect(resultat.articles.allSatisfy { $0.messageID == contenu.id })
    #expect(resultat.articles.first { $0.nom == "pommes de terre" }?.quantite == (try Quantite(texte: "1,5")))
}

@Test func messageCompletEtAncre() async throws {
    let moteur = MoteurBouchon(.reponse { _ in .init(articles: ["3 œufs", "500 g de farine"]) })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(
        texteRecu("Prends 500 g de farine et 3 œufs, merci !"), cible: .message)
    #expect(resultat.statut == .complet)
    #expect(resultat.moteur == .embarque)
    #expect(resultat.articles.map(\.nom) == ["farine", "œufs"])
    #expect(resultat.articles.map(\.quantite) == [Quantite(500), Quantite(3)])
}

@Test func messagePartielSiCitationsInventeesOuTronquees() async throws {
    let moteur = MoteurBouchon(
        .reponse { _ in .init(articles: ["500 g de farine", "5 kg d’avoine", "pain", "3 œufs"]) })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(
        texteRecu("1500 g de farine, 1,5 kg d’avoine, du pain et 3 œufs"), cible: .message)
    #expect(resultat.statut == .partiel)
    #expect(resultat.moteur == .embarque)
    #expect(resultat.articles.map(\.nom) == ["pain", "œufs"])
}

@Test(arguments: [("1 1/2 kg", "1/2 kg"), ("1 ½ kg", "½ kg"), ("2 à 3 kg", "3 kg")])
func citationNeCoupePasUneMesureComposee(mesure: String, tronquee: String) async throws {
    let moteur = MoteurBouchon(.reponse { _ in .init(articles: ["\(tronquee) de pommes", "pain"]) })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(
        texteRecu("Achète \(mesure) de pommes et du pain"), cible: .message)
    #expect(resultat.statut == .partiel)
    #expect(resultat.articles.map(\.nom) == ["pain"])
}

@Test func echecsNettoyesEtRepliManuel() async throws {
    let moteur = MoteurBouchon(.erreur)
    let extracteur = Extracteur(moteurIA: moteur)
    let vide = try await extracteur.extraire(texteRecu("  "), cible: .recette)
    #expect(vide.statut == .echec)
    #expect(vide.cause == .rienTrouve)
    #expect(vide.recette == BrouillonRecette())
    let erreur = try await extracteur.extraire(texteRecu("pommes\nlait"), cible: .message)
    #expect(erreur.statut == .partiel)
    #expect(erreur.cause == .iaEnErreur)
    #expect(erreur.articles.map(\.nom) == ["pommes", "lait"])
    let aucunArticle = try await extracteur.extraire(texteRecu("-----"), cible: .message)
    #expect(aucunArticle.statut == .echec)
    #expect(aucunArticle.cause == .iaEnErreur)
}

@Test(arguments: [CauseExtraction.horsLigne, .pageInaccessible, .delai])
func causePageEtLienConserve(_ cause: CauseExtraction) async throws {
    let moteur = MoteurBouchon(.erreur)
    let extracteur = Extracteur(telechargeur: PageBouchon { _ in throw cause }, moteurIA: moteur)
    let resultat = try await extracteur.extraire(texteRecu("https://recettes.example/", type: .url), cible: .recette)
    #expect(resultat.statut == .echec)
    #expect(resultat.cause == cause)
    #expect(resultat.texteSource == "https://recettes.example/")
    #expect(resultat.urlSource?.absoluteString == resultat.texteSource)
    #expect(resultat.messageAccesPage?.contains("coller le texte") == true)
    #expect(await moteur.appelsBudget == 0)
}

@Test func atsProduitUnMessageExplicite() async throws {
    let extracteur = Extracteur(telechargeur: PageBouchon { _ in throw ErreurAccesPage.httpBloque })
    let resultat = try await extracteur.extraire(texteRecu("http://recettes.example/", type: .url), cible: .recette)
    #expect(resultat.cause == .pageInaccessible)
    #expect(resultat.messageAccesPage?.contains("HTTP est bloqué") == true)
}

@Test func reductionDuBlocPuisDecoupageOrdonne() async throws {
    let morceau1 = "Tarte express\nIngrédients"
    let morceau2 = "2 œufs\n200 g de farine"
    let bloc = morceau1 + "\n" + morceau2
    let original =
        "Publicité " + String(repeating: "🍪", count: 80) + "\n" + bloc
        + "\nAvis\n" + String(repeating: "Très bon ! ", count: 80)
    let moteur = MoteurBouchon(.reponse { _ in .init() }, budget: 28)
    let resultat = try await Extracteur(moteurIA: moteur).extraire(texteRecu(original), cible: .recette)
    #expect(await moteur.morceaux == [morceau1, morceau2])
    #expect(resultat.texteSource == original)
    #expect(resultat.statut == .partiel)
    #expect(resultat.cause == .rienTrouve)
}

@Test func generationConcateneeSurTroisMorceaux() async throws {
    let morceaux = ["tomates", "farine", "chocolat"]
    let moteur = MoteurBouchon(.reponse { .init(articles: [$0]) }, budget: 8)
    let resultat = try await Extracteur(moteurIA: moteur).extraire(
        texteRecu(morceaux.joined(separator: "\n")), cible: .message)
    #expect(await moteur.morceaux == morceaux)
    #expect(resultat.statut == .complet)
    #expect(resultat.articles.map(\.nom) == morceaux)
}

@Test func decoupageNeCoupePasUneFractionMixte() async throws {
    let moteur = MoteurBouchon(
        .reponse { texte in
            if texte.contains("1 1/2 kg de pommes") { return .init(articles: ["1 1/2 kg de pommes"]) }
            if texte.contains("1/2 kg de pommes") { return .init(articles: ["1/2 kg de pommes"]) }
            return .init()
        }, budget: 20)
    let resultat = try await Extracteur(moteurIA: moteur).extraire(
        texteRecu("Achète pour demain 1 1/2 kg de pommes"), cible: .message)
    #expect(await moteur.morceaux == ["Achète pour demain", "1 1/2 kg de pommes"])
    #expect(resultat.statut == .complet)
    #expect(resultat.articles.first?.quantite == (try Quantite(texte: "3/2")))
}

@Test func contenuTropLongPreserveLeDecoupageManuel() async throws {
    let moteur = MoteurBouchon(.erreur, budget: 8)
    let resultat = try await Extracteur(moteurIA: moteur).extraire(
        texteRecu("tomates\ncitrons\nchocolat\nfarine"), cible: .message)
    #expect(resultat.statut == .partiel)
    #expect(resultat.cause == .contenuTropLong)
    #expect(resultat.articles.count == 4)
    #expect(await moteur.morceaux == ["tomates"])
}

@Test func contenuTropLongPreserveLesTroisResultatsGeneres() async throws {
    let morceaux = ["tomates", "citrons", "chocolat", "farine"]
    let texte = morceaux.joined(separator: "\n")
    let moteur = MoteurBouchon(.reponse { .init(articles: [$0]) }, budget: 8)
    let resultat = try await Extracteur(moteurIA: moteur).extraire(texteRecu(texte), cible: .message)
    #expect(resultat.statut == .partiel)
    #expect(resultat.cause == .contenuTropLong)
    #expect(resultat.texteSource == texte)
    #expect(resultat.articles.map(\.nom) == Array(morceaux.prefix(3)))
    #expect(await moteur.morceaux == Array(morceaux.prefix(3)))
}

@Test func recetteTronqueeRestePartielleAvecTousLesChamps() async throws {
    let texte = """
        On prépare un cake à la cannelle.
        Il faut 2 œufs et de la patience.
        On mélange et on enfourne.
        Puis on attend encore une bonne demi-heure.
        Enfin il faudra 100 g de farine.
        """
    let moteur = MoteurBouchon(
        .reponse { _ in
            .init(titre: "cake à la cannelle", ingredients: ["2 œufs"], etapes: ["On mélange et on enfourne."])
        }, budget: 35)
    let resultat = try await Extracteur(moteurIA: moteur).extraire(texteRecu(texte), cible: .recette)
    #expect(resultat.recette?.titre == "cake à la cannelle")
    #expect(resultat.recette?.ingredients.map(\.nom) == ["œufs"])
    #expect(resultat.recette?.etapes == ["On mélange et on enfourne."])
    #expect(resultat.statut == .partiel)
    #expect(resultat.cause == .contenuTropLong)

    let distant = try await Extracteur(moteurIA: moteur).extraire(texteRecu(texte), cible: .recette) { _, _, _ in
        .init(ingredients: ["100 g de farine"], etapes: ["Puis on attend encore une bonne demi-heure."])
    }
    #expect(distant.moteur == .cleExterne)
    #expect(distant.recette?.ingredients.map(\.nom) == ["œufs", "farine"])
    #expect(distant.recette?.etapes == resultat.recette?.etapes)
    #expect(distant.statut == .partiel)
    #expect(distant.cause == .contenuTropLong)
}

@Test func repliConsentiSuitLeMoteurEmbarque() async throws {
    let moteur = MoteurBouchon(.indisponible)
    let recu = texteRecu("Prends 3 œufs, merci !")
    let resultat = try await Extracteur(moteurIA: moteur).extraire(recu, cible: .message) { contenu, cible, local in
        #expect(contenu == recu)
        #expect(cible == .message)
        #expect(local.cause == .iaIndisponible)
        #expect(local.statut == .partiel)
        #expect(await moteur.appelsBudget == 1)
        return .init(articles: ["3 œufs"])
    }
    #expect(resultat.statut == .complet)
    #expect(resultat.moteur == .cleExterne)
    #expect(resultat.articles.map(\.nom) == ["œufs"])

    let enEchec = try await Extracteur(moteurIA: moteur).extraire(recu, cible: .message) { _, _, _ in
        throw CauseExtraction.fournisseurEnErreur
    }
    #expect(enEchec.statut == .partiel)
    #expect(enEchec.cause == .fournisseurEnErreur)
    #expect(enEchec.articles.count == 1)
}

@Test func repliIgnorePourUnResultatComplet() async throws {
    let moteur = MoteurBouchon(.reponse { _ in .init(articles: ["3 œufs"]) })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(
        texteRecu("3 œufs"), cible: .message
    ) { _, _, _ in
        Issue.record("Le repli a été appelé pour un résultat complet.")
        return .init()
    }
    #expect(resultat.moteur == .embarque)
}

@Test func repliConserveLesEtapesDejaLues() async throws {
    let originale = try fixture("10-prose", "txt")
    let premiere = "J’ai pesé 350 g de farine"
    let suivante = "on laisse lever la pâte près du four pendant deux heures."
    let moteur = MoteurBouchon(.reponse { _ in .init(ingredients: ["350 g de farine"], etapes: [suivante]) })
    let resultat = try await Extracteur(moteurIA: moteur).extraire(texteRecu(originale), cible: .recette) {
        _, _, local in
        #expect(local.recette?.etapes == [suivante])
        return .init(
            titre: "brioche à la fleur d’oranger",
            etapes: [premiere, "laisse lever la pâte près du four"])
    }
    #expect(resultat.statut == .complet)
    #expect(resultat.moteur == .cleExterne)
    #expect(resultat.recette?.etapes == [suivante])
}

@Test(.timeLimit(.minutes(1))) func annulationPendantLaGeneration() async {
    let moteur = MoteurBouchon(.lent)
    let tache = Task {
        try await Extracteur(moteurIA: moteur).extraire(texteRecu("2 œufs"), cible: .message)
    }
    await moteur.attendrePremierMorceau()
    tache.cancel()
    await #expect(throws: CancellationError.self) { try await tache.value }
}

@Test func annulationALaReceptionDeLaPage() async {
    let client = PageBouchon { _ in
        withUnsafeCurrentTask { $0?.cancel() }
        return "<h1>Crêpes</h1>"
    }
    let tache = Task {
        try await Extracteur(telechargeur: client).extraire(
            texteRecu("https://recettes.example/", type: .url), cible: .recette)
    }
    await #expect(throws: CancellationError.self) { try await tache.value }
}

private struct LecteurBouchon: LecteurImage {
    var texte = "3 œufs"

    func lireTexte(_ image: Data) async throws -> String {
        #expect(image == Data([42]))
        return texte
    }
}

@Test func imageAvecEtSansLecteur() async throws {
    let image = ContenuRecu(type: .image, contenu: Data([42]), origine: .phototheque)
    let sansLecteur = try await Extracteur().extraire(image, cible: .recette)
    #expect(sansLecteur.statut == .echec)
    #expect(sansLecteur.cause == .rienTrouve)
    let lu = try await Extracteur(lecteurImage: LecteurBouchon()).extraire(image, cible: .recette)
    #expect(lu.statut == .partiel)
    #expect(lu.recette?.ingredients.first?.nom == "œufs")
    #expect(lu.texteSource == "3 œufs")
}

@Test func photoConserveLeTitreDeTete() async throws {
    let recette = try await recetteLueSurPhoto("MOELLEUX AUX ABRICOTS\nDessert du jour\n2 œufs\nMélanger les œufs.")
    #expect(recette.titre == "MOELLEUX AUX ABRICOTS")
    #expect(recette.ingredients.map(\.nom) == ["œufs"])
}

@Test(arguments: ["POUR 6 PERSONNES", "Pour 6 parts", "6 portions"])
func photoLitLesPortionsApresUnIngredient(mention: String) async throws {
    let recette = try await recetteLueSurPhoto("Compote\nIngrédients\n2 pommes\n\(mention)\nCuire les pommes.")
    #expect(recette.portions == 6)
    #expect(recette.ingredients.map(\.nom) == ["pommes"])
}

@Test func photoIgnoreUneMentionDePortionsIllisible() async throws {
    let recette = try await recetteLueSurPhoto("Compote\nIngrédients\n2 pommes\nPOUR & PERSONNES\nCuire les pommes.")
    #expect(recette.portions == nil)
    #expect(recette.ingredients.map(\.nom) == ["pommes"])
}

@Test(arguments: ["15 min de préparation - 25 min de cuisson", "Préparation : 15 minutes", "25 min"])
func photoEcarteLesDureesDesIngredients(duree: String) async throws {
    let recette = try await recetteLueSurPhoto("Compote\nIngrédients\n\(duree)\n2 pommes\nCuire les pommes.")
    #expect(recette.titre == "Compote")
    #expect(recette.ingredients.map(\.nom) == ["pommes"])
    #expect(recette.etapes == ["Cuire les pommes."])
}

@Test func photoEcarteUneDureePlaceeAvantLeTitre() async throws {
    let recette = try await recetteLueSurPhoto("Temps de préparation : 15 min\nCompote\n2 pommes\nCuire les pommes.")
    #expect(recette.titre == "Compote")
    #expect(recette.ingredients.map(\.nom) == ["pommes"])
}

@Test func photoEcarteLesLignesSansNom() async throws {
    let recette = try await recetteLueSurPhoto(
        "Compote\nIngrédients\n\n•\n— ... !\n70 g\n1/2\nkg\nQS\n(au goût)\nde\n2 pommes\nCuire les pommes.")
    #expect(recette.ingredients.map(\.nom) == ["pommes"])
}

@Test func photoSignaleUneLigneAvecUnNomPotentielEtUneQuantiteCollee() async throws {
    let recette = try await recetteLueSurPhoto("Tarte\nIngrédients\n250gfarine\n2 pommes\nBeurrer le moule.")
    #expect(recette.statut == .partiel)
    #expect(recette.ingredients.first?.texteOrigine == "250gfarine")
    #expect(recette.ingredients.first?.ligneNonComprise == true)
    #expect(recette.ingredients.last?.nom == "pommes")
}

@Test func photoDistingueEtapeEtIngredientDoseNumerotes() async throws {
    let recette = try await recetteLueSurPhoto(
        "Cake\nIngrédients\n1. 2 œufs\n2. deux pommes\n3. farine : 200 g\n1-Filtrer le mélange.\n2-Cuire au four.")
    #expect(recette.ingredients.map(\.nom) == ["œufs", "pommes", "farine"])
    #expect(recette.ingredients.map(\.quantite) == [Quantite(2), Quantite(2), Quantite(200)])
    #expect(recette.etapes == ["Filtrer le mélange.", "Cuire au four."])
}

@Test(arguments: ["Une fois le lait tiède, incorporer la levure.", "Peser le sucre : 200 g"])
func photoReconnaitUneEtapeAvecUneQuantite(texte: String) async throws {
    let recette = try await recetteLueSurPhoto("Cake\nIngrédients\n2 œufs\n1. \(texte)\n2. Cuire au four.")
    #expect(recette.ingredients.map(\.nom) == ["œufs"])
    #expect(recette.etapes == [texte, "Cuire au four."])
}

@Test(arguments: [
    "6 abricots\nou 12 oreillons d'abricots au sirop", "6 abricots\nOU 12 oreillons d'abricots au sirop",
    "6 abricots ou 12 oreillons\nd'abricots au sirop",
])
func photoRattacheLAlternativeSurLaMemeLigne(alternative: String) async throws {
    let recette = try await recetteLueSurPhoto("Compote\nIngrédients\n1. \(alternative)\n2. 2 pommes\nCuire ensemble.")
    #expect(recette.ingredients.map { $0.nom.lowercased() } == ["abricots", "pommes"])
    #expect(recette.ingredients.first?.quantite == Quantite(6))
    #expect(
        recette.ingredients.first?.alternatives == [
            try AlternativeIngredient(nom: "oreillons d'abricots au sirop", quantite: Quantite(12), unite: .piece)
        ])
}

@Test func photoGardeUnIngredientPonctue() async throws {
    let recette = try await recetteLueSurPhoto(
        "Dessert\nIngrédients\ncrème fraîche épaisse au choix.\n2 pommes\nServir frais.")
    #expect(recette.ingredients.map(\.nom) == ["crème fraîche épaisse au choix.", "pommes"])
    #expect(recette.etapes == ["Servir frais."])
}

@Test func photoRattacheLesRetoursDeLigneDesEtapesNumerotees() async throws {
    let recette = try await recetteLueSurPhoto(
        """
        Moelleux aux abricots
        Ingrédients
        3 œufs
        chocolat au lait
        1-Fouetter les œufs jusqu'à ce
        que le mélange double de volume. Ajouter
        les biscuits puis incorporer le beurre fondu.
        2-Cuire à 180 °C.
        """)
    #expect(recette.ingredients.map(\.nom) == ["œufs", "chocolat au lait"])
    #expect(
        recette.etapes == [
            "Fouetter les œufs jusqu'à ce que le mélange double de volume. Ajouter les biscuits puis incorporer le beurre fondu.",
            "Cuire à 180 °C.",
        ])
}

@Test(arguments: [
    "que le mélange double de volume. Ajouter les biscuits", "Incorporer le beurre fondu", "verser dans le moule.",
    "riger puis incorporer le beurre fondu:", "Délayer la levure dans le lait.",
])
func photoClasseUnFragmentDePreparationCommeEtape(fragment: String) async throws {
    let recette = try await recetteLueSurPhoto("Moelleux\nIngrédients\n3 œufs\n\(fragment)")
    #expect(recette.ingredients.map(\.nom) == ["œufs"])
    #expect(recette.etapes == [fragment])
}

private func recetteLueSurPhoto(_ texte: String) async throws -> BrouillonRecette {
    let image = ContenuRecu(type: .image, contenu: Data([42]), origine: .phototheque)
    let resultat = try await Extracteur(lecteurImage: LecteurBouchon(texte: texte)).extraire(image, cible: .recette)
    return try #require(resultat.recette)
}

struct StructurePhotoRevueTests {
    @Test func mesureSurLaLignePrecedente() async throws {
        let recette = try await recetteLueSurPhoto("Gâteau\n2 œufs\n200 g\nde farine\nCuire au four.")
        #expect(recette.ingredients.map(\.nom) == ["œufs", "farine"])
        #expect(recette.ingredients.map(\.quantite) == [Quantite(2), Quantite(200)])
    }

    @Test(arguments: ["", "Ingrédients\n"])
    func instructionAvecMesure(entete: String) async throws {
        let recette = try await recetteLueSurPhoto(
            "Gâteau\n\(entete)2 œufs\n1. Dans un saladier, verser le lait : 200 ml\n2. Cuire au four.")
        #expect(recette.ingredients.map(\.nom) == ["œufs"])
        #expect(recette.etapes == ["Dans un saladier, verser le lait : 200 ml", "Cuire au four."])
    }

    @Test func numerotationDesIngredients() async throws {
        let recette = try await recetteLueSurPhoto("Crème\nIngrédients\n1. SEL\n1 citron\nMélanger le tout.")
        #expect(recette.ingredients.map { $0.nom.lowercased() } == ["sel", "citron"])
        #expect(recette.etapes == ["Mélanger le tout."])
    }

    @Test func premiereEtapeNumeroteeApresLesIngredients() async throws {
        let recette = try await recetteLueSurPhoto(
            "Gâteau\nIngrédients\n2 œufs\n1. Ouvrir le four.\n2. Enfourner le gâteau.")
        #expect(recette.ingredients.map(\.nom) == ["œufs"])
        #expect(recette.etapes == ["Ouvrir le four.", "Enfourner le gâteau."])
    }

    @Test(arguments: ["POUR 6 PERSONNES", "Pour 6 personnes (moule de 22 cm)"])
    func portionsAvantIngredientSansMesure(mention: String) async throws {
        let recette = try await recetteLueSurPhoto("Mousse\n\(mention)\nCHOCOLAT NOIR\n2 œufs\nMélanger le tout.")
        #expect(recette.titre == "Mousse")
        #expect(recette.portions == 6)
        #expect(recette.ingredients.map { $0.nom.lowercased() } == ["chocolat noir", "œufs"])
    }

    @Test func portionsAvecPrecisionApresUnIngredient() async throws {
        let recette = try await recetteLueSurPhoto(
            "Mousse\nIngrédients\n2 œufs\nPour 6 personnes (moule de 22 cm)\nMélanger le tout.")
        #expect(recette.portions == 6)
        #expect(recette.ingredients.map(\.nom) == ["œufs"])
    }

    @Test func difficulteApresLesPortions() async throws {
        let recette = try await recetteLueSurPhoto("Gâteau\nPour 6 personnes\nFacile\n2 œufs\nCuire au four.")
        #expect(recette.portions == 6)
        #expect(recette.ingredients.map(\.nom) == ["œufs"])
    }

    @Test func dureeEnJours() async throws {
        let recette = try await recetteLueSurPhoto(
            "Pâte\nIngrédients\n200 g de farine\n2 jours de repos\nMélanger le tout.")
        #expect(recette.ingredients.map(\.nom) == ["farine"])
    }
}

@Test func repliPhotoConserveSeulementLesCitationsDuTexteLu() async throws {
    let image = ContenuRecu(type: .image, contenu: Data([42]), origine: .phototheque)
    let sansLecteur = try await Extracteur().extraire(image, cible: .message) { _, _, _ in
        Issue.record("Une photo sans texte vérifiable a déclenché le repli.")
        return .init(articles: ["3 œufs"])
    }
    #expect(sansLecteur.cause == .rienTrouve)
    let resultat = try await Extracteur(lecteurImage: LecteurBouchon()).extraire(image, cible: .message) {
        _, _, _ in .init(articles: ["3 œufs", "du sucre"])
    }
    #expect(resultat.moteur == .cleExterne)
    #expect(resultat.statut == .partiel)
    #expect(resultat.cause == .fournisseurEnErreur)
    #expect(resultat.articles.map(\.nom) == ["œufs"])
}

@Test func recettePhotoRestePartielleSiUneEtapeNestPasAncree() async throws {
    let image = ContenuRecu(type: .image, contenu: Data([42]), origine: .phototheque)
    let lecteur = LecteurBouchon(texte: try fixture("10-prose", "txt"))
    let extrait = "on laisse lever la pâte près du four pendant deux heures."
    let resultat = try await Extracteur(lecteurImage: lecteur).extraire(image, cible: .recette) { _, _, _ in
        .init(
            titre: "brioche à la fleur d’oranger", ingredients: ["350 g de farine"],
            etapes: [extrait, "Ajouter le sucre."])
    }
    #expect(resultat.recette?.etapes == [extrait])
    #expect(resultat.moteur == .cleExterne)
    #expect(resultat.statut == .partiel)
    #expect(resultat.cause == .fournisseurEnErreur)
}

@Test func analyseUneRecetteNoteeDansNotes() async throws {
    let texte = """
        Gratin de courgettes
        Pour 4 personnes
        Ingrédients
        - [ ] 3 courgettes
        - [x] 20 cl de crème
        ✓ 100 g de gruyère
        Préparation
        1. Couper les courgettes.
        2. Cuire 30 minutes.
        """
    let resultat = try await Extracteur().extraire(texteRecu(texte), cible: .recette)
    let recette = try #require(resultat.recette)
    #expect(recette.titre == "Gratin de courgettes")
    #expect(recette.ingredients.map(\.nom) == ["courgettes", "crème", "gruyère"])
    #expect(recette.etapes.count == 2)
}

@Test func lesCasesACocherSontDesPuces() {
    #expect(retirerPuce("- [ ] 3 courgettes") == "3 courgettes")
    #expect(retirerPuce("[x] sel") == "sel")
    #expect(retirerPuce("[x]ylitol") == "[x]ylitol")
}
