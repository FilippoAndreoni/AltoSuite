# AltoSuite

[Scarica le app · Downloads](https://filippoandreoni.github.io/AltoSuite/) · [Release](https://github.com/FilippoAndreoni/AltoSuite/releases) · [MIT](LICENSE)

Due utility indipendenti per la barra dei menu del Mac, scritte in Swift e SwiftUI. Le schermate mostrano dati di esempio.

| [AltoBar](AltoBar/LEGGIMI.txt) | [TokenBar](TokenBar/LEGGIMI.txt) |
|:---:|:---:|
| <img src="docs/alto.png" width="340" alt="AltoBar"> | <img src="docs/token.png" width="250" alt="TokenBar"> |
| CPU, RAM, temperature e ventola | Token locali e quote di Codex e Claude Code |

## Italiano

Scarica uno ZIP dalla pagina delle release, estrailo e sposta l’app in Applicazioni. Le beta sono compilate in formato universale per Mac Intel e Apple Silicon da macOS 14. Avvio verificato su M1 con macOS 26, anche tramite Rosetta 2. Manca una prova su un Mac Intel fisico. **Firma locale, nessuna autenticazione Apple.** Gatekeeper può bloccare l’apertura. Consulta la [guida Apple](https://support.apple.com/it-it/102445) oppure compila il progetto.

- **AltoBar** legge i sensori disponibili localmente. La regolazione manuale è sperimentale e limitata al MacBook Pro M1 da 13″ del 2020. Richiede autorizzazione amministratore e lo strumento firmato di [Stats](https://github.com/exelban/stats), installato separatamente. La sequenza manuale è stata provata in simulazione. Lascia la modalità automatica in caso di dubbio.
- **TokenBar** legge i registri locali e la cache di Claude. Gli aggiornamenti CLI opzionali richiedono Codex o Claude Code già autenticati in `/usr/local/bin`, `/opt/homebrew/bin`, `~/.local/bin`. Per Claude avvia `/usage` in una cartella già accettata da Claude Code. L’aggiornamento automatico è disattivato di default. La chiave Admin facoltativa serve solo per il report di spesa di Anthropic.

## English

AltoSuite contains two standalone SwiftUI menu bar apps with an Italian interface. Download either ZIP, extract it and drag the app into Applications. Universal binaries for Intel and Apple silicon, macOS 14+. Launch tested on M1 with macOS 26 natively and under Rosetta 2. No physical Intel Mac tested. **Ad hoc signed, not notarized.** Gatekeeper may block opening. See [Apple’s guidance](https://support.apple.com/en-us/102445) or build locally.

- **AltoBar** tracks CPU, memory, temperature and fan speed. Sensor support varies. Experimental manual fan control is limited to the 2020 13-inch M1 MacBook Pro and requires admin authorization and the separately installed Stats utility. Manual operation was tested in simulation only. Keep automatic mode enabled if unsure.
- **TokenBar** reads local usage logs and the Claude cache. Optional quota refresh uses authenticated Codex or Claude Code tools in `/usr/local/bin`, `/opt/homebrew/bin`, `~/.local/bin`. It runs Claude’s `/usage` in a previously trusted project. Automatic refresh is off by default. An optional Anthropic Admin key enables organization cost reports.

## Compilazione locale / Local build

Mac con Xcode / Mac with Xcode. From the repository root, run either command.

```sh
bash AltoBar/build.sh
bash TokenBar/build.sh
```

The app is built inside its own source directory. No third-party packages are needed for compilation. Please omit keys, logs and personal information from issue reports.

## Riferimenti / References

[Stats](https://github.com/exelban/stats) · [SketchyBar](https://github.com/FelixKratz/SketchyBar) · [CodexBar](https://github.com/steipete/CodexBar)
