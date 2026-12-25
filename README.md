# AltoSuite

[Download](https://filippoandreoni.github.io/AltoSuite/) · [Release](https://github.com/FilippoAndreoni/AltoSuite/releases) · [Licenza MIT](LICENSE)

Cinque app per la barra dei menu di macOS 14 o successivo. Scegli quelle che ti servono. Lo stesso file funziona su Apple Silicon e Intel. Le immagini mostrano dati di esempio.

![Le tre viste di ciascuna app con dati di esempio](docs/confronto.png)

Ogni app ha tre formati, Estesa, Media e Solo icona. Per riordinare le icone nella barra dei menu tieni premuto ⌘ mentre le trascini.

## Lingue e anteprime

Le cinque app seguono la lingua di macOS e supportano italiano, inglese, francese e tedesco. Per impostare una lingua diversa per una singola app, apri Impostazioni di Sistema → Generali → Lingua e zona → Applicazioni. Riapri l’app dopo la modifica.

Il sito permette di scegliere tra Alba, Studio, Notte, Indice e Pop. La lingua e il formato delle anteprime sono indipendenti dalle impostazioni delle app. La scelta resta nel browser e nel link.

## Installazione

Queste istruzioni riguardano i nuovi DMG. Per le beta precedenti in formato ZIP usa il file LEGGIMI incluso nel download.

1. Apri il DMG, trascina l’app in Applicazioni ed espelli il disco. Se usi già AltoBar, esci prima di passare a StatBar.
2. Apri l’app da Applicazioni. Segui la breve configurazione iniziale.
3. In Impostazioni trovi Avvia al login e Aggiornamenti automatici, attivi per impostazione predefinita. Il pulsante ⓘ apre le informazioni sull’app e il comando per disinstallarla.

I cinque DMG della versione 1.4.2-beta.1 sono firmati con Developer ID e autenticati da Apple. Le copie compilate in locale senza Developer ID possono essere bloccate da Gatekeeper. [Informazioni Apple](https://support.apple.com/it-it/102445).

**StatBar** mostra le app che usano più CPU e RAM. In Sistema scegli CPU o RAM e passa da Grafico ad App. Le letture disponibili dipendono dal modello. Il controllo manuale è sperimentale, integrato e limitato al MacBook Pro M1 da 13″ del 2020 con una ventola. Richiede autorizzazione amministratore al momento dell’uso. Testato in simulazione. Consigliamo Automatico.

**TokenBar** legge i consumi locali. Per aggiornare le quote puoi usare Codex, Claude Code o entrambi. Accedi al servizio nel rispettivo programma e scegli *Verifica accessi*. Se il programma manca, *Configura* apre la guida ufficiale o il selettore del Finder. Homebrew e le chiavi API non sono necessari per i contatori. L’aggiornamento delle quote è facoltativo. Per Claude viene eseguito /usage in un progetto già autorizzato. Il report aziendale di spesa richiede una chiave Admin Anthropic separata.

**ClipBar** inizia in pausa. Scegli *Attiva* per conservare le copie sul Mac. Premi ⇧⌘V, fai clic su una voce e incolla con ⌘V. Per evitare che informazioni sensibili finiscano nella cronologia, sospendi la raccolta prima di copiarle. Consulta [archiviazione e limiti](ClipBar/LEGGIMI.txt).

**NetBar** mostra download e upload in tempo reale e i consumi per app di oggi, 7 o 30 giorni. Conserva sul Mac nomi, identificativi e totali giornalieri per app per 30 giorni. Le verifiche di IP pubblico, ping e velocità sono facoltative. [Dettagli](NetBar/LEGGIMI.txt).

**ToolBar** elabora file e testo in locale. Trascina un file sull’icona oppure incollalo con ⌘V. Puoi unire PDF, estrarre testo, comprimere immagini e video e creare copie senza modificare gli originali. [Dettagli](ToolBar/LEGGIMI.txt).

## Aggiornamenti e rimozione

Sparkle controlla ogni giorno il feed su GitHub Pages. Scarica automaticamente le nuove versioni disponibili. Puoi disattivare gli aggiornamenti automatici dalle impostazioni di ciascuna app. Le richieste di aggiornamento contattano GitHub. I dati locali degli appunti non vengono inclusi. Disinstalla disattiva l’avvio al login, azzera le preferenze e sposta app e dati gestiti nel Cestino. I programmi esterni e i file originali restano sul Mac.

## Build from source

On a Mac with Xcode, run the script for the app you want. The first build downloads the pinned [Sparkle](https://sparkle-project.org/) release and checks its SHA-256 digest. Universal builds go to `.build/apps`. Tested locally on Apple Silicon. Testing on a physical Intel Mac is pending.

```sh
bash AltoBar/build.sh
bash TokenBar/build.sh
bash ClipBar/build.sh
bash NetBar/build.sh
bash ToolBar/build.sh
```

Building ToolBar requires CMake and downloads a pinned copy of libwebp. Its license and patent grant are bundled in the app. Copy the built app to Applications and launch it there. Use Settings for updates and ⓘ to uninstall. Local builds are ad hoc signed. See [release instructions](Tools/RELEASE.md). Do not include private logs, credentials or clipboard contents in issue reports.
