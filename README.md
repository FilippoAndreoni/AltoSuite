# Alto Suite

[Scarica Alto Suite](https://filippoandreoni.github.io/AltoSuite/) · [Release](https://github.com/FilippoAndreoni/AltoSuite/releases)

Cinque barre in una sola app gratuita per macOS 14 o successivo. Un unico DMG per Apple Silicon e Intel, firmato con Developer ID e autenticato da Apple. Il test su hardware Intel resta da effettuare.

![Le tre viste di ciascuna barra con dati di esempio](docs/confronto.png)

## Installazione

1. Se usi le app separate, salva gli elementi temporanei, disattiva il loro avvio al login e chiudile.
2. Apri il DMG, trascina Alto Suite in Applicazioni ed espelli il disco.
3. Al primo avvio scegli *Apri Alto Suite*. La donazione è facoltativa. Attiva le barre che ti servono. Scegli per ognuna Estesa, Media o Solo icona. Per spostarle tieni premuto ⌘ mentre trascini.

Quando apri una barra, il pannello precedente si chiude. Usa la puntina per tenerlo aperto. Puoi fissare più pannelli contemporaneamente.

L’icona a griglia nei pannelli riapre Alto Suite. Da qui puoi gestire l’avvio al login e gli aggiornamenti automatici, attivi di default. In **Autorizzazioni** puoi verificare anche le notifiche e il servizio della ventola. Gli avvisi sulle quote si attivano in TokenBar. La suite segue la lingua di macOS e supporta italiano, inglese, francese e tedesco.

## Le cinque barre

**StatBar** mostra le app che usano più CPU e RAM. La percentuale CPU è riferita alla capacità complessiva del Mac. In Sistema scegli CPU o RAM e passa da Grafico ad App. Le letture disponibili dipendono dal modello. Il controllo manuale è sperimentale, integrato e limitato al MacBook Pro M1 da 13″ del 2020 con una ventola. In Alto Suite → Autorizzazioni, scegli Controllo ventola e segui la guida per consentire ad Alto Suite di funzionare in background. Dopo 10 minuti la ventola torna in automatico. Testato in simulazione. Consigliamo Automatico.

**TokenBar** legge i consumi locali. Per aggiornare le quote puoi usare Codex, Claude Code o entrambi. Accedi al servizio nel rispettivo programma e scegli *Verifica accessi*. Se il programma manca, *Configura* apre la guida ufficiale o il selettore del Finder. Homebrew e le chiavi API non sono necessari per i contatori. L’aggiornamento delle quote è facoltativo. Per Claude viene eseguito /usage in un progetto già autorizzato. Il report aziendale di spesa richiede una chiave Admin Anthropic separata.

**ClipBar** inizia in pausa. Scegli *Attiva* per conservare le copie sul Mac. Premi ⇧⌘V, fai clic su una voce e incolla con ⌘V. Per evitare che informazioni sensibili finiscano nella cronologia, sospendi la raccolta prima di copiarle. Consulta [archiviazione e limiti](https://github.com/FilippoAndreoni/AltoSuite/blob/legacy-standalone/ClipBar/LEGGIMI.txt).

**NetBar** mostra download e upload in tempo reale e i consumi per app di oggi, 7 o 30 giorni. Conserva sul Mac nomi, identificativi e totali giornalieri per app per 30 giorni. Le verifiche di IP pubblico, ping e velocità sono facoltative. [Dettagli](https://github.com/FilippoAndreoni/AltoSuite/blob/legacy-standalone/NetBar/LEGGIMI.txt).

**ToolBar** elabora file e testo in locale. Trascina un file sull’icona oppure incollalo con ⌘V. Puoi unire PDF, estrarre testo, comprimere immagini e video e creare copie senza modificare gli originali. [Dettagli](https://github.com/FilippoAndreoni/AltoSuite/blob/legacy-standalone/ToolBar/LEGGIMI.txt).

## Licenza e sorgenti

Alto Suite è gratuita e a codice chiuso. Dalla versione 2.0.2 puoi utilizzarla per scopi personali e professionali secondo la [licenza d’uso](docs/AltoSuite-License.txt). I contributi sono facoltativi. Per condividere l’app usa il [sito ufficiale](https://filippoandreoni.github.io/AltoSuite/).

Questa repository pubblica ospita il sito, i download e gli aggiornamenti. Per installare Alto Suite scarica il DMG. Gli archivi automatici del sito non contengono i sorgenti della suite.

I [sorgenti storici delle cinque app separate](https://github.com/FilippoAndreoni/AltoSuite/tree/legacy-standalone) restano disponibili con la [licenza MIT originale](docs/legacy-mit.txt). I componenti di terzi mantengono le rispettive licenze.
