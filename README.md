# AltoSuite

[Download](https://filippoandreoni.github.io/AltoSuite/) · [Release](https://github.com/FilippoAndreoni/AltoSuite/releases) · [Licenza MIT](LICENSE)

Tre app per la barra dei menu di macOS 14 o successivo. Scegli quelle che ti servono. Lo stesso file funziona su Apple Silicon e Intel. Le immagini mostrano dati di esempio.

| [StatBar](AltoBar/LEGGIMI.txt) | [TokenBar](TokenBar/LEGGIMI.txt) | [ClipBar](ClipBar/LEGGIMI.txt) |
|---|---|---|
| ![StatBar](docs/alto.png) | ![TokenBar](docs/token.png) | ![ClipBar](docs/clip.png) |
| CPU, RAM, temperatura e ventola | Consumi di Codex e Claude Code | Cronologia locale degli appunti |

## Installazione

Queste istruzioni riguardano i nuovi DMG. Per le beta precedenti in formato ZIP usa il file LEGGIMI incluso nel download.

1. Apri il DMG, trascina l’app in Applicazioni ed espelli il disco. Se usi già AltoBar, esci prima di passare a StatBar.
2. Apri l’app da Applicazioni. Segui la breve configurazione iniziale.
3. Per ritrovare la configurazione usa l’ingranaggio in fondo al pannello esteso. Qui puoi controllare gli aggiornamenti o disinstallare l’app.

I tre DMG della versione 0.3.0-beta.1 sono firmati con Developer ID e autenticati da Apple. Le copie compilate in locale senza Developer ID possono essere bloccate da Gatekeeper. [Informazioni Apple](https://support.apple.com/it-it/102445).

**StatBar** è pronta all’apertura. Le letture disponibili dipendono dal modello. Il controllo manuale è sperimentale, integrato e limitato al MacBook Pro M1 da 13″ del 2020 con una ventola. Richiede autorizzazione amministratore al momento dell’uso. Testato in simulazione. Consigliamo Automatico.

**TokenBar** legge i consumi locali. Per aggiornare le quote puoi usare Codex, Claude Code o entrambi. Accedi al servizio nel rispettivo programma e scegli *Verifica accessi*. Se il programma manca, *Configura* apre la guida ufficiale o il selettore del Finder. Homebrew e le chiavi API non sono necessari per i contatori. L’aggiornamento delle quote è facoltativo. Per Claude viene eseguito /usage in un progetto già autorizzato. Il report aziendale di spesa richiede una chiave Admin Anthropic separata.

**ClipBar** inizia in pausa. Scegli *Attiva* per conservare le copie sul Mac. Premi ⇧⌘V, fai clic su una voce e incolla con ⌘V. Per evitare che informazioni sensibili finiscano nella cronologia, sospendi la raccolta prima di copiarle. Consulta [archiviazione e limiti](ClipBar/LEGGIMI.txt).

## Aggiornamenti e rimozione

Sparkle controlla ogni giorno il feed su GitHub Pages. L’installazione richiede conferma. Puoi disattivare il controllo o avviarlo manualmente. Le richieste di aggiornamento contattano GitHub. I dati locali degli appunti non vengono inclusi. Disinstalla disattiva l’avvio al login, azzera le preferenze e sposta app e dati gestiti nel Cestino. I programmi esterni e i file originali restano sul Mac.

## Build from source

On a Mac with Xcode, run the script for the app you want. The first build downloads the pinned [Sparkle](https://sparkle-project.org/) release and checks its SHA-256 digest. Universal builds go to `.build/apps`. Tested locally on Apple Silicon. Testing on a physical Intel Mac is pending.

```sh
bash AltoBar/build.sh
bash TokenBar/build.sh
bash ClipBar/build.sh
```

Open the DMG, drag the app into Applications and launch it there. Use the gear in the expanded panel to configure updates or uninstall. Local builds are ad hoc signed. See [release instructions](Tools/RELEASE.md). Do not include private logs, credentials or clipboard contents in issue reports.
