import NoteCraftKit
import UIKit

/// Prepares the App Store screenshots. `-ScreenshotDemo YES` writes demo documents to NoteCraft on the device,
/// `-ScreenshotDocument <name>` opens one of them, `-ScreenshotLayout previewOnly` picks the Markdown layout and
/// `-ScreenshotAppearance dark` the appearance. Screenshot runs never ask for a rating.
enum ScreenshotMode {
    static var isActive: Bool {
        UserDefaults.standard.bool(forKey: "ScreenshotDemo")
    }

    static var documentName: String? {
        UserDefaults.standard.string(forKey: "ScreenshotDocument")
    }

    static var layout: MarkdownLayout? {
        UserDefaults.standard.string(forKey: "ScreenshotLayout").flatMap(MarkdownLayout.init(rawValue:))
    }

    static var appearance: UIUserInterfaceStyle {
        switch UserDefaults.standard.string(forKey: "ScreenshotAppearance") {
        case "dark": .dark
        case "light": .light
        default: .unspecified
        }
    }

    /// The demo documents in German or English, the same as in the Mac screenshots.
    static func demoDocuments(german: Bool) -> [(name: String, text: String)] {
        german ? germanDocuments : englishDocuments
    }

    /// Writes the demo documents into `folder` and returns their addresses.
    @discardableResult
    static func writeDemoDocuments(to folder: URL, german: Bool) throws -> [URL] {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try demoDocuments(german: german).map { document in
            let url = folder.appendingPathComponent(document.name)
            try contents(of: document).write(to: url)
            return url
        }
    }

    /// The bytes of a demo document: the customer lists as Windows-1252 with CRLF, like a file from Windows, so the
    /// encoding shows below the file name; everything else as UTF-8 with LF.
    static func contents(of document: (name: String, text: String)) throws -> Data {
        guard document.name.hasSuffix(".csv") else { return Data(document.text.utf8) }
        return try TextEncoding.windows1252.encode(LineEnding.normalize(document.text, to: .crlf))
    }

    private static let nginx = """
    server {
        listen 443 ssl;
        server_name example.com;

        root /var/www/example;
        index index.html;

        location / {
            try_files $uri $uri/ =404;
        }

        location /api/ {
            proxy_pass http://127.0.0.1:8080/;
            proxy_set_header Host $host;
        }
    }

    """

    private static let log = """
    2026-10-27 09:14:02 INFO  Server started on port 8080
    2026-10-27 09:14:05 INFO  Connected to database
    2026-10-27 09:21:47 WARN  Slow query (812 ms): SELECT * FROM orders
    2026-10-27 09:22:10 INFO  GET /api/orders 200 34 ms
    2026-10-27 09:25:33 ERROR Payment service timeout after 30 s
    2026-10-27 09:25:34 INFO  Retrying payment request (1/3)

    """

    private static let englishDocuments: [(name: String, text: String)] = [
        ("response.json", """
        {
          "id": 4211,
          "status": "shipped",
          "items": [
            { "sku": "NB-200", "name": "Notebook", "quantity": 2 },
            { "sku": "PN-010", "name": "Pen", "quantity": 5 }
          ],
          "shipping": { "carrier": "DHL", "tracking": "00340434161094015902" }
        }

        """),
        ("Meeting notes.txt", """
        Team sync, Tuesday

        - NoteCraft 1.4 comes to iPhone and iPad
        - Store texts are ready in English and German
        - Screenshots: Mac, iPhone, iPad

        Open questions
        - Which screenshot goes first?
        - Who checks the German texts?

        Next meeting: Thursday, 10:00

        """),
        ("Release checklist.md", """
        # Release checklist

        Version **1.4** brings NoteCraft to iPhone and iPad.

        ## Before the release
        - [x] Update the store texts
        - [x] Take new screenshots
        - [ ] Submit for review
        - [ ] Publish on *December 18*

        ## Languages

        | Language | Store texts | Screenshots |
        | --- | --- | --- |
        | English | done | done |
        | German | done | in progress |

        > Documents in the NoteCraft folder in iCloud Drive are on every device.

        Run `swift test` before every release.

        """),
        ("customers.csv", """
        Name;City;Country
        José García;Málaga;Spain
        Zoë Müller;Zürich;Switzerland
        François Dubois;Besançon;France
        Søren Østergaard;Århus;Denmark
        Anna Nováková;Brno;Czechia

        """),
        ("nginx.conf", nginx),
        ("server.log", log)
    ]

    private static let germanDocuments: [(name: String, text: String)] = [
        ("antwort.json", """
        {
          "id": 4211,
          "status": "versendet",
          "artikel": [
            { "sku": "NB-200", "name": "Notizbuch", "menge": 2 },
            { "sku": "KS-010", "name": "Kugelschreiber", "menge": 5 }
          ],
          "versand": { "dienst": "DHL", "sendung": "00340434161094015902" }
        }

        """),
        ("Besprechung.txt", """
        Teamrunde, Dienstag

        - NoteCraft 1.4 kommt auf iPhone und iPad
        - Store-Texte auf Deutsch und Englisch sind fertig
        - Screenshots: Mac, iPhone, iPad

        Offene Fragen
        - Welcher Screenshot kommt zuerst?
        - Wer prüft die deutschen Texte?

        Nächstes Treffen: Donnerstag, 10:00 Uhr

        """),
        ("Release-Checkliste.md", """
        # Release-Checkliste

        Version **1.4** bringt NoteCraft auf iPhone und iPad.

        ## Vor der Veröffentlichung
        - [x] Store-Texte aktualisieren
        - [x] Neue Screenshots aufnehmen
        - [ ] Zur Prüfung einreichen
        - [ ] Am *18. Dezember* veröffentlichen

        ## Sprachen

        | Sprache | Store-Texte | Screenshots |
        | --- | --- | --- |
        | Englisch | fertig | fertig |
        | Deutsch | fertig | in Arbeit |

        > Dokumente im Ordner „NoteCraft“ in iCloud Drive sind auf allen Geräten da.

        Vor jeder Veröffentlichung `swift test` ausführen.

        """),
        ("kunden.csv", """
        Name;Ort;Straße
        Jürgen Weiß;Köln;Hauptstraße 12
        Änne Schäfer;München;Bahnhofstraße 3
        Özlem Yüksel;Düsseldorf;Königsallee 8
        Martin Groß;Nürnberg;Lorenzer Platz 1
        Sören Löwe;Lübeck;Mühlenstraße 5

        """),
        ("nginx.conf", nginx),
        ("server.log", log)
    ]
}
