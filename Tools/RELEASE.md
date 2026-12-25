# Distribuzione di AltoSuite

Usa Xcode, CMake, Python 3 e una sessione macOS con accesso al Portachiavi. Il pacchetto contiene Sparkle 2.11.1 con la relativa licenza. La chiave privata EdDSA di Sparkle è nel Portachiavi sotto AltoSuite. Per un fork genera una coppia propria con generate_keys, aggiorna SUPublicEDKey e SUFeedURL in tutti e cinque i plist e cambia gli URL delle release. Non pubblicare credenziali.

Per una release Developer ID verifica il certificato nel Portachiavi e configura le credenziali di notarizzazione tramite il prompt sicuro di Apple. Per un profilo già esistente imposta NOTARY_PROFILE. Non passare password a riga di comando.

```sh
security find-identity -v -p codesigning
xcrun notarytool store-credentials AltoSuite
export IDENTITY="Developer ID Application: Nome (TEAMID)"
export RELEASE_TAG=v1.4.2-beta.1
python3 Tools/check-locales.py
bash AltoBar/build.sh
bash TokenBar/build.sh
bash ClipBar/build.sh
bash NetBar/build.sh
bash ToolBar/build.sh
bash Tools/package.sh
bash Tools/check.sh
```

Per prove locali ometti IDENTITY e il profilo di notarizzazione. Questi DMG non sono destinati alla distribuzione pubblica. Il packaging richiede la chiave Sparkle. L’archivio temporaneo è in .build/dist. Prima di ogni release incrementa CFBundleVersion e aggiorna CFBundleShortVersionString, tag e sito. Usa un output pulito per ogni release.

Quando IDENTITY è impostata, la firma hardened runtime avviene dal componente più interno verso l’esterno. Il digest di StatFan viene calcolato dopo la sua firma. Il packaging richiede una firma Developer ID Application e invia ad Apple il DMG firmato contenente l’app e applica il ticket al DMG prima della firma Sparkle. Verifica anche Gatekeeper su un Mac diverso e il comportamento dell’aggiornamento da una versione precedente.

Dopo approvazione pubblica i cinque DMG e SHA256SUMS.txt nella release GitHub del tag scelto. Verifica i download pubblici. Copia i file XML da .build/dist/updates in docs/updates solo quando gli asset definitivi sono disponibili. Non riutilizzare i feed delle anteprime dopo aver firmato di nuovo le app.
