import Foundation
import PersilladeCore
import Testing

@Test func ordreEtRepriseDeLaFileSurDisque() async throws {
    let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
    defer { try! FileManager.default.removeItem(at: dossier) }
    let premier = ContenuRecu(
        type: .url, contenu: Data("https://example.org".utf8), origine: .feuillePartage,
        recuLe: Date(timeIntervalSince1970: 2))
    let second = ContenuRecu(
        type: .texte, contenu: Data("2 œufs".utf8), origine: .pressePapiers,
        recuLe: Date(timeIntervalSince1970: 1))
    do {
        let file = FileEntree(dossier: dossier)
        try await file.deposer(premier)
        try await file.deposer(second)
        try await file.garderTexteDeRepli("Potage\n1 carotte", pour: premier.id)
        try await file.deposer(premier)
    }

    let relance = FileEntree(dossier: dossier)
    let lecture = try await relance.lire()
    #expect(lecture.contenus == [premier, second])
    #expect(lecture.textesDeRepli == [premier.id: "Potage\n1 carotte"])
    #expect(try await FileEntree(dossier: dossier).lire().contenus == [premier, second])
    try await relance.retirer(id: premier.id)
    let restante = try await FileEntree(dossier: dossier).lire()
    #expect(restante.contenus == [second])
    #expect(restante.textesDeRepli.isEmpty)
}

@Test func contenuIllisibleIsoleSansPerte() async throws {
    let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
    defer { try! FileManager.default.removeItem(at: dossier) }
    let donnees = Data("{".utf8)
    let suffixe = UUID().uuidString + ".json"
    try donnees.write(to: dossier.appending(path: "00000000000000000001-" + suffixe))
    try FileManager.default.createDirectory(
        at: dossier.appending(path: "00000000000000000002-" + suffixe), withIntermediateDirectories: false)
    let valide = try #require(ContenuRecu(texte: "Sel", origine: .feuillePartage))
    let file = FileEntree(dossier: dossier)
    try await file.deposer(valide)

    let lecture = try await file.lire()
    #expect(lecture.contenus == [valide])
    #expect(lecture.fichiersIllisibles.count == 2)
    let copie = try #require(lecture.fichiersIllisibles.first)
    #expect(try Data(contentsOf: copie) == donnees)
    let repertoire = try #require(lecture.fichiersIllisibles.last)
    #expect(try repertoire.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true)
    let suivante = try await file.lire()
    #expect(suivante.contenus == [valide])
    #expect(suivante.fichiersIllisibles.isEmpty)
}

@Test func depotsConcurrentsDepuisDeuxFiles() async throws {
    let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try! FileManager.default.removeItem(at: dossier) }
    let app = FileEntree(dossier: dossier)
    let extensionPartage = FileEntree(dossier: dossier)
    let contenus = (1...20).map {
        ContenuRecu(type: .texte, contenu: Data(String($0).utf8), origine: .feuillePartage)
    }
    try await withThrowingTaskGroup(of: Void.self) { groupe in
        for (index, contenu) in contenus.enumerated() {
            let file = index.isMultiple(of: 2) ? app : extensionPartage
            groupe.addTask { try await file.deposer(contenu) }
        }
        try await groupe.waitForAll()
    }
    let lecture = try await app.lire()
    #expect(Set(lecture.contenus.map(\.id)) == Set(contenus.map(\.id)))
    let fichiers = try FileManager.default.contentsOfDirectory(atPath: dossier.path())
    #expect(Set(fichiers.map { $0.prefix(20) }).count == contenus.count)
}

@Test @MainActor func interpreteLesFournisseursDePartageEtDeCollage() async throws {
    let url = try #require(URL(string: "https://example.org/recette"))
    let lien = try await ContenuRecu.charger([NSItemProvider(object: url as NSURL)], origine: .feuillePartage)
    #expect(lien.type == .url)
    #expect(lien.origine == .feuillePartage)
    #expect(lien.contenu == Data(url.absoluteString.utf8))

    for (texte, type) in [
        ("  https://example.org/recette\n", ContenuRecu.TypeContenu.url),
        ("Pâtes\nVoir https://example.org/recette", .texte),
        ("file:///tmp/recette", .texte),
    ] {
        let recu = try await ContenuRecu.charger(
            [NSItemProvider(object: texte as NSString)], origine: .pressePapiers)
        #expect(recu.type == type)
        #expect(recu.origine == .pressePapiers)
        #expect(recu.contenu == Data((type == .url ? url.absoluteString : texte).utf8))
    }
}

@Test @MainActor func accepteUnFournisseurPublicText() async throws {
    let fournisseur = NSItemProvider()
    let donnees = Data("Poireaux".utf8)
    fournisseur.registerDataRepresentation(forTypeIdentifier: "public.text", visibility: .all) { terminer in
        terminer(donnees, nil)
        return nil
    }
    let recu = try await ContenuRecu.charger([fournisseur], origine: .feuillePartage)
    #expect(recu.type == .texte)
    #expect(recu.contenu == donnees)
}

@Test @MainActor func decodeLeTexteArchiveParSafari() async throws {
    let fournisseur = NSItemProvider()
    let texte = "Poireaux et crème"
    let archive = try NSKeyedArchiver.archivedData(
        withRootObject: texte as NSString, requiringSecureCoding: true)
    fournisseur.registerDataRepresentation(forTypeIdentifier: "public.plain-text", visibility: .all) { terminer in
        terminer(archive, nil)
        return nil
    }
    let recu = try await ContenuRecu.charger([fournisseur], origine: .feuillePartage)
    #expect(recu.type == .texte)
    #expect(recu.contenu == Data(texte.utf8))
}

private func fournisseurTexte(_ texte: String) -> NSItemProvider {
    NSItemProvider(object: texte as NSString)
}

@Test @MainActor func preferLeTexteDUneNoteAuLienQuElleContient() async throws {
    let note = "Gratin\n3 courgettes\nCuire 30 minutes.\nhttps://example.org/source"
    let url = try #require(URL(string: "https://example.org/source"))
    let recu = try await ContenuRecu.charger(
        [NSItemProvider(object: url as NSURL), fournisseurTexte(note)], origine: .feuillePartage)
    #expect(recu.type == .texte)
    #expect(recu.contenu == Data(note.utf8))
}

@Test @MainActor func garderLeLienQuandLeTexteNEnEstQueLeTitre() async throws {
    let url = try #require(URL(string: "https://example.org/recette"))
    let recu = try await ContenuRecu.charger(
        [fournisseurTexte("Gratin de courgettes"), NSItemProvider(object: url as NSURL)],
        origine: .feuillePartage)
    #expect(recu.type == .url)
    #expect(recu.contenu == Data(url.absoluteString.utf8))
}

@Test @MainActor func ignoreLesImagesDUneNote() async throws {
    let image = NSItemProvider()
    image.registerDataRepresentation(forTypeIdentifier: "public.jpeg", visibility: .all) { terminer in
        terminer(Data([0xFF, 0xD8]), nil)
        return nil
    }
    let note = "Gratin\u{FFFC}\r\n3 courgettes\u{2028}Cuire."
    let recu = try await ContenuRecu.charger([image, fournisseurTexte(note)], origine: .feuillePartage)
    #expect(recu.type == .texte)
    #expect(recu.contenu == Data("Gratin\n3 courgettes\nCuire.".utf8))
}

@Test @MainActor func retientLaPlusLongueNoteEtLeTexteJoint() async throws {
    let recu = try await ContenuRecu.charger(
        [fournisseurTexte("Gratin")], textesJoints: ["Gratin\n3 courgettes\nCuire."],
        origine: .feuillePartage)
    #expect(recu.contenu == Data("Gratin\n3 courgettes\nCuire.".utf8))
    let joint = try await ContenuRecu.charger(
        [], textesJoints: ["Poireaux\nCrème"], origine: .feuillePartage)
    #expect(joint.type == .texte)
}

@Test @MainActor func neLitPasLeTexteEnrichiCommeDuTexte() async throws {
    let rtf = NSItemProvider()
    rtf.registerDataRepresentation(forTypeIdentifier: "public.rtf", visibility: .all) { terminer in
        terminer(Data("{\\rtf1\\ansi Gratin\\par\n3 courgettes}".utf8), nil)
        return nil
    }
    let url = try #require(URL(string: "https://example.org/recette"))
    let recu = try await ContenuRecu.charger(
        [rtf, NSItemProvider(object: url as NSURL)], origine: .feuillePartage)
    #expect(recu.type == .url)
}

@Test @MainActor func unTitreLongNEcartePasLaNote() async throws {
    let url = try #require(URL(string: "https://example.org/recette"))
    let titre = "Le meilleur gratin de courgettes de toute la famille, version d’été"
    let recu = try await ContenuRecu.charger(
        [NSItemProvider(object: url as NSURL), fournisseurTexte(titre), fournisseurTexte("Gratin\nCuire.")],
        origine: .feuillePartage)
    #expect(recu.contenu == Data("Gratin\nCuire.".utf8))
}

@Test @MainActor func unLienEnTexteGardeLaPrioriteSurSonTitre() async throws {
    let lien = NSItemProvider()
    lien.registerDataRepresentation(forTypeIdentifier: "public.plain-text", visibility: .all) { terminer in
        terminer(Data("https://example.org/recette".utf8), nil)
        return nil
    }
    let recu = try await ContenuRecu.charger(
        [lien, fournisseurTexte("Gratin de courgettes")],
        origine: .feuillePartage)
    #expect(recu.type == .url)
}
