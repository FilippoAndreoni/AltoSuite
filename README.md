# Alto Suite

[Scarica Alto Suite](https://filippoandreoni.github.io/AltoSuite/) · [Release](https://github.com/FilippoAndreoni/AltoSuite/releases)

Cinque barre in una sola app gratuita per macOS 14 o successivo. Un unico DMG per Apple Silicon e Intel, firmato con Developer ID e autenticato da Apple. Il test su hardware Intel resta da effettuare.

![Le tre viste di ciascuna barra con dati di esempio](docs/confronto.png)

## Installazione

1. Se usi le app separate, salva gli elementi temporanei, disattiva il loro avvio al login e chiudile.
2. Apri il DMG, trascina Alto Suite in Applicazioni ed espelli il disco.
3. Apri Alto Suite e attiva le barre che ti servono. Scegli per ognuna Estesa, Media o Solo icona. Per spostarle tieni premuto ⌘ mentre trascini.

L’icona a griglia nei pannelli riapre Alto Suite. Da qui puoi gestire l’avvio al login e gli aggiornamenti automatici, attivi di default. La suite segue la lingua di macOS e supporta italiano, inglese, francese e tedesco.

## Le cinque barre

**StatBar** mostra le app che usano più CPU e RAM. La percentuale CPU è riferita alla capacità complessiva del Mac. In Sistema scegli CPU o RAM e passa da Grafico ad App. Le letture disponibili dipendono dal modello. Il controllo manuale è sperimentale, integrato e limitato al MacBook Pro M1 da 13″ del 2020 con una ventola. Richiede autorizzazione amministratore al momento dell’uso. Testato in simulazione. Consigliamo Automatico.

**TokenBar** legge i consumi locali. Per aggiornare le quote puoi usare Codex, Claude Code o entrambi. Accedi al servizio nel rispettivo programma e scegli *Verifica accessi*. Se il programma manca, *Configura* apre la guida ufficiale o il selettore del Finder. Homebrew e le chiavi API non sono necessari per i contatori. L’aggiornamento delle quote è facoltativo. Per Claude viene eseguito /usage in un progetto già autorizzato. Il report aziendale di spesa richiede una chiave Admin Anthropic separata.

**ClipBar** inizia in pausa. Scegli *Attiva* per conservare le copie sul Mac. Premi ⇧⌘V, fai clic su una voce e incolla con ⌘V. Per evitare che informazioni sensibili finiscano nella cronologia, sospendi la raccolta prima di copiarle. Consulta [archiviazione e limiti](ClipBar/LEGGIMI.txt).

**NetBar** mostra download e upload in tempo reale e i consumi per app di oggi, 7 o 30 giorni. Conserva sul Mac nomi, identificativi e totali giornalieri per app per 30 giorni. Le verifiche di IP pubblico, ping e velocità sono facoltative. [Dettagli](NetBar/LEGGIMI.txt).

**ToolBar** elabora file e testo in locale. Trascina un file sull’icona oppure incollalo con ⌘V. Puoi unire PDF, estrarre testo, comprimere immagini e video e creare copie senza modificare gli originali. [Dettagli](ToolBar/LEGGIMI.txt).

## Codice delle versioni precedenti

I sorgenti pubblici delle cinque app separate restano disponibili con [licenza MIT](LICENSE). Gli archivi automatici del repository contengono questi sorgenti e il sito. Per installare la suite 2.0.1 usa il DMG nelle release.

## Build delle app separate

On a Mac with Xcode, run the script for the app you want. The first build downloads the pinned [Sparkle](https://sparkle-project.org/) release and checks its SHA-256 digest. Universal builds go to `.build/apps`. Tested locally on Apple Silicon. Testing on a physical Intel Mac is pending.

```sh
bash AltoBar/build.sh
bash TokenBar/build.sh
bash ClipBar/build.sh
bash NetBar/build.sh
bash ToolBar/build.sh
```

Building ToolBar requires CMake and downloads a pinned copy of libwebp. Its license and patent grant are bundled in the app. Copy the built app to Applications and launch it there. Use Settings for updates and ⓘ to uninstall. Local builds are ad hoc signed. See [release instructions](Tools/RELEASE.md). Do not include private logs, credentials or clipboard contents in issue reports.
