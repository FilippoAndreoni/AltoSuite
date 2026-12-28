const $ = s => document.querySelector(s);
const all = s => Array.from(document.querySelectorAll(s));
const choose = $('select');
const params = new URLSearchParams(location.search);
function saved(key) {
  try {return params.get(key) || localStorage.getItem('alto.'+key)} catch {return params.get(key)}
}
function save(key, val) {
  try {localStorage.setItem('alto.'+key,val)} catch {}
  const url = new URL(location.href);
  url.searchParams.set(key,val);
  history.replaceState(null,'',url);
}
if (params.has('style')) {
  const clean = new URL(location.href);
  clean.searchParams.delete('style');
  history.replaceState(null, '', clean);
}
all('article .preview').forEach(p=>{

  for(const img of p.children){
    function measure(){
      if (img.className === 'wide' && p.querySelector('.example')) return;
      p.style.setProperty('--'+img.className,img.naturalWidth/2+'px');
    }
    if(img.complete) measure(); else img.onload=measure;
  }
});
all('input').forEach(r=>{
  if(r.value===(saved('mode')||(innerWidth<=510?'icon':'mid'))) r.checked=true;
  r.onchange=()=>{document.body.dataset.mode=r.value;save('mode',r.value)};
});
document.body.dataset.mode=$('input:checked').value;
const nodes=all('h1,.intro p,label span,.compat a,.summary p,.note,summary,details p,footer .notes');
const translations={
  it:nodes.map(n=>n.innerHTML),
  en:[
    'Your Mac at a glance.','Five menu bars in one free app. Turn on just the ones you need.',
    'Expanded','Medium','Icon only','Compare all 15 views ↗',
    'Monitor CPU, memory, temperature, fan speed and battery. See which apps use the most resources.',
    'Track usage, quotas and reset times for Codex and Claude Code.',
    'Press ⇧⌘V for clipboard history or drag files to the temporary shelf.',
    'See live network traffic and compare data usage by app today and over 7 or 30 days.',
    'Compress photos and videos, merge PDFs and extract text from images on your Mac.',
    'Previews use sample data. Choose a format for each bar and hold ⌘ while dragging to reorder icons.',
    'Installation and updates',
    'If you use the standalone apps, save temporary files and quit them first. Open the DMG, drag Alto Suite to Applications and eject the disk. Open Alto Suite and turn on the bars you want.',
    'One Developer ID signed, Apple-notarized DMG for Apple Silicon and Intel. Chip detection runs in your browser. Testing on a physical Intel Mac is pending.',
    'Opening a bar closes the previous panel. Use the pin to keep it open. Launch at login and automatic updates are on by default. Change them in Alto Suite. When an update is ready, choose “Update” in any bar or “Later” for a reminder in 24 hours. If you quit sooner, the update may install on exit. Reopen the dashboard with the grid button in any bar or launch Alto Suite again from Applications. Open <b>Permissions</b> to check login, notifications and fan control.',
    'Features, requirements and privacy',
    '<b>StatBar</b> shows the sensors available on your Mac. CPU percentages use total Mac capacity. CPU and memory rankings update only while visible. Experimental manual fan control is limited to the 13-inch 2020 MacBook Pro M1 with one fan. In Alto Suite → Permissions, select Fan control and follow the steps to allow Alto Suite to run in the background. The fan returns to automatic mode after 10 minutes.',
    '<b>TokenBar</b> reads local logs. Sign in to Codex or Claude Code in the corresponding command-line tool to update quotas. Either one works.',
    '<b>ClipBar</b> starts paused. Enable history to save copies locally. Pause before copying sensitive data. The shelf clears when you quit.',
    '<b>NetBar</b> keeps app names, identifiers and daily usage on your Mac for 30 days, starting at first launch. App estimates include all interfaces. Ping, public IP and speed tests contact Cloudflare, ipify and Apple respectively, only on request.',
    '<b>ToolBar</b> processes files locally and saves new copies. Estimates for long videos use a sample.',
    'Beta 2.0.12 · Release notes ↗'
  ],
  fr:[
    'Votre Mac en un clin d’œil.','Cinq barres dans une app gratuite. Activez celles dont vous avez besoin.',
    'Étendu','Moyen','Icône seule','Comparer les 15 vues ↗',
    'Surveillez processeur, mémoire, température, ventilateur et batterie. Repérez les apps les plus gourmandes.',
    'Suivez la consommation, les quotas et leur renouvellement dans Codex et Claude Code.',
    'Ouvrez l’historique avec ⇧⌘V ou glissez des fichiers dans le dépôt temporaire.',
    'Suivez le trafic en direct et comparez la consommation par app du jour, sur 7 ou 30 jours.',
    'Compressez photos et vidéos, fusionnez des PDF et extrayez le texte des images sur votre Mac.',
    'Les aperçus utilisent des exemples. Choisissez un format par barre et maintenez ⌘ en faisant glisser les icônes pour les réorganiser.',
    'Installation et mises à jour',
    'Si vous utilisez les anciennes apps, enregistrez les fichiers temporaires et quittez ces apps. Ouvrez le DMG, glissez Alto Suite dans Applications et éjectez le disque. Ouvrez Alto Suite et activez les barres de votre choix.',
    'Un seul DMG signé avec Developer ID et notarié par Apple pour les Mac Apple Silicon et Intel. La détection se fait dans le navigateur. Les tests sur un Mac Intel physique restent à réaliser.',
    'Quand vous ouvrez une barre, le panneau précédent se ferme. Épinglez-le pour le garder ouvert. Le lancement à la connexion et les mises à jour automatiques sont activés par défaut. Modifiez ces options dans Alto Suite. Lorsqu’une mise à jour est prête, choisissez « Mettre à jour » dans une barre ou « Plus tard » pour un rappel dans 24 heures. Si vous quittez l’app avant, la mise à jour peut s’installer à la fermeture. Utilisez le bouton en forme de grille dans une barre ou rouvrez Alto Suite depuis Applications. Dans <b>Autorisations</b>, vérifiez le lancement à la connexion, les notifications et le contrôle du ventilateur.',
    'Fonctions, configuration et confidentialité',
    '<b>StatBar</b> affiche les capteurs disponibles. Les pourcentages CPU sont rapportés à la capacité totale du Mac. Les classements CPU et RAM sont actualisés uniquement à l’écran. Le contrôle manuel expérimental du ventilateur est réservé au MacBook Pro M1 13 pouces de 2020 à un ventilateur. Dans Alto Suite → Autorisations, choisissez Contrôle du ventilateur et suivez le guide pour autoriser Alto Suite à fonctionner en arrière-plan. Le ventilateur repasse en mode automatique au bout de 10 minutes.',
    '<b>TokenBar</b> lit les journaux locaux. Connectez-vous à Codex ou Claude Code dans le terminal pour actualiser les quotas. Un seul outil suffit.',
    '<b>ClipBar</b> démarre en pause. Activez l’historique pour enregistrer les copies sur le Mac. Suspendez-le avant de copier des données sensibles. Le dépôt se vide à la fermeture.',
    '<b>NetBar</b> conserve sur le Mac les noms, identifiants et volumes quotidiens par app pendant 30 jours à partir du premier lancement. Les estimations incluent toutes les interfaces. Ping, IP publique et test de débit contactent respectivement Cloudflare, ipify et Apple à votre demande.',
    '<b>ToolBar</b> traite les fichiers localement et crée des copies. Les estimations des vidéos longues utilisent un échantillon.',
    'Bêta 2.0.12 · Notes de version ↗'
  ],
  de:[
    'Dein Mac auf einen Blick.','Fünf Menüleisten-Tools in einer kostenlosen App. Aktiviere nur die, die du brauchst.',
    'Erweitert','Mittel','Nur Symbol','Alle 15 Ansichten vergleichen ↗',
    'Prüfe CPU, RAM, Temperatur, Lüfter und Akku. Sieh, welche Apps am meisten verbrauchen.',
    'Verfolge Verbrauch, Kontingente und Rücksetzzeiten für Codex und Claude Code.',
    'Öffne den Verlauf mit ⇧⌘V oder ziehe Dateien in die temporäre Ablage.',
    'Sieh den Datenverkehr live und vergleiche die Nutzung je App für heute, 7 oder 30 Tage.',
    'Komprimiere Fotos und Videos, verbinde PDFs und extrahiere Text aus Bildern auf deinem Mac.',
    'Die Vorschau zeigt Beispieldaten. Wähle das Format für jede App und halte beim Verschieben der Symbole ⌘ gedrückt.',
    'Installation und Updates',
    'Wenn du die bisherigen Apps nutzt, sichere temporäre Dateien und beende die Apps. Öffne die DMG-Datei, ziehe Alto Suite in Programme und wirf das Volume aus. Öffne Alto Suite und aktiviere die gewünschten Tools.',
    'Ein mit Developer ID signiertes und von Apple notarisiertes DMG für Apple Silicon und Intel. Dein Browser erkennt den Chip lokal. Der Test auf einem Intel-Mac steht noch aus.',
    'Wenn du eine Leiste öffnest, schließt sich das vorherige Fenster. Mit der Stecknadel bleibt es geöffnet. Automatische Updates und der Start bei der Anmeldung sind voreingestellt. Ändere sie in Alto Suite. Sobald ein Update bereitsteht, wähle in einer Leiste „Aktualisieren“ oder „Später“ für eine Erinnerung in 24 Stunden. Wenn du die App vorher beendest, kann das Update beim Beenden installiert werden. Öffne die Übersicht über das Rastersymbol in einem Tool oder starte Alto Suite erneut aus dem Ordner „Programme“. Unter <b>Berechtigungen</b> kannst du den Start bei der Anmeldung, Mitteilungen und die Lüftersteuerung prüfen.',
    'Funktionen, Voraussetzungen und Datenschutz',
    '<b>StatBar</b> zeigt die verfügbaren Sensoren. CPU-Prozente beziehen sich auf die Gesamtkapazität des Mac. Die CPU- und RAM-Listen werden nur aktualisiert, wenn sie sichtbar sind. Die experimentelle Lüftersteuerung ist auf das MacBook Pro M1 von 2020 mit 13 Zoll und einem Lüfter beschränkt. Wähle in Alto Suite unter „Berechtigungen“ die Lüftersteuerung und folge der Anleitung, um Alto Suite im Hintergrund zu erlauben. Nach 10 Minuten wechselt der Lüfter zurück in den Automatikmodus.',
    '<b>TokenBar</b> liest lokale Protokolle. Melde dich für die Kontingente im Terminal bei Codex oder Claude Code an. Ein Tool reicht aus.',
    '<b>ClipBar</b> startet pausiert. Aktiviere den Verlauf für lokale Kopien und pausiere ihn vor dem Kopieren sensibler Daten. Die Ablage wird beim Beenden geleert.',
    '<b>NetBar</b> speichert ab dem ersten Start App-Namen, Kennungen und Tageswerte 30 Tage auf dem Mac. Die Schätzungen umfassen alle Schnittstellen. Ping, öffentliche IP und Geschwindigkeitstest kontaktieren nur auf Anfrage Cloudflare, ipify bzw. Apple.',
    '<b>ToolBar</b> verarbeitet Dateien lokal und erstellt Kopien. Schätzungen für lange Videos beruhen auf einer Stichprobe.',
    'Beta 2.0.12 · Versionshinweise ↗'
  ]
};
const ui={
 it:['Scarica','Lingua','Formato anteprime','Mac rilevato'],
 en:['Download','Language','Preview size','Detected Mac'],
 fr:['Télécharger','Langue','Format des aperçus','Mac détecté'],
 de:['Laden','Sprache','Vorschauformat','Erkannter Mac']
};
let chip='';
const examples={
  it:['12 appunti · 3 file','4 file · 2 selezionati'],
  en:['12 clips · 3 files','4 files · 2 selected'],
  fr:['12 copies · 3 fichiers','4 fichiers · 2 choisis'],
  de:['12 Kopien · 3 Dateien','4 Dateien · 2 markiert']
};
const messages={
 it:{share:'Condividi Alto Suite',copied:'Link copiato',copy:'Copia il link'},
 en:{
  "phase": "In development", "remote": "Control your Mac from your iPhone. See your desktop live, move the pointer and type with your phone’s keyboard. Open Spotlight or switch apps with a tap.", "remoteNote": "Requires separate Mac and iPhone apps and a local Wi-Fi connection. Not included in Alto Suite.",
  license:'License',give:'Support the project',terms:'PayPal · One-time contribution · Choose any amount',
  light:'Lightweight, even with all five bars.',download:'Download',disk:'Installed app',ram:'Average RAM',cpu:'Average total CPU share',
  test:'Alto Suite 2.0.1 on an 8-core MacBook Pro M1. We measured the main process for 2 minutes with all five bars running in the background. Usage varies by Mac and activity.',
  free:'Alto Suite is free.',claim:'If it makes your Mac a better place, you can support its development.',
  share:'Share Alto Suite',copied:'Link copied',copy:'Copy the link'
 },
 fr:{
  "phase": "En développement", "remote": "Pilotez votre Mac depuis votre iPhone. Affichez le bureau en direct, déplacez le pointeur et saisissez du texte avec le clavier du téléphone. Touchez un bouton pour ouvrir Spotlight ou changer d’app.", "remoteNote": "Nécessite deux apps distinctes pour Mac et iPhone et une connexion Wi-Fi locale. RemoteBar est séparée d’Alto Suite.",
  license:'Licence',give:'Soutenir le projet',terms:'PayPal · Soutien ponctuel · Montant libre',
  light:'Légère, même avec les cinq barres.',download:'À télécharger',disk:'App installée',ram:'RAM moyenne',cpu:'Part moyenne du CPU',
  test:'Alto Suite 2.0.1 sur MacBook Pro M1 à 8 cœurs. Mesure du processus principal pendant 2 minutes avec les cinq barres actives en arrière-plan. Les résultats varient selon le Mac et son utilisation.',
  free:'Alto Suite est gratuite.',claim:'Si elle rend votre Mac plus agréable au quotidien, vous pouvez soutenir son développement.',
  share:'Partager Alto Suite',copied:'Lien copié',copy:'Copier le lien'
 },
 de:{
  "phase": "In Entwicklung", "remote": "Steuere deinen Mac vom iPhone aus. Sieh deinen Schreibtisch live, bewege den Zeiger und tippe auf der iPhone-Tastatur. Mit einem Fingertipp öffnest du Spotlight oder wechselst die App.", "remoteNote": "Erfordert separate Apps für Mac und iPhone und eine lokale WLAN-Verbindung. Nicht in Alto Suite enthalten.",
  license:'Lizenz',give:'Projekt unterstützen',terms:'PayPal · Einmaliger Beitrag · Freier Betrag',
  light:'Schlank, auch mit allen fünf Tools.',download:'Download',disk:'Installierte App',ram:'RAM im Schnitt',cpu:'Ø Anteil an der Gesamt-CPU',
  test:'Alto Suite 2.0.1 auf einem MacBook Pro M1 mit 8 Kernen. Wir haben den Hauptprozess 2 Minuten lang mit allen fünf Tools im Hintergrund gemessen. Die Werte variieren je nach Mac und Nutzung.',
  free:'Alto Suite ist kostenlos.',claim:'Wenn dir dein Mac damit mehr Freude macht, kannst du die Weiterentwicklung unterstützen.',
  share:'Alto Suite teilen',copied:'Link kopiert',copy:'Link kopieren'
 }
};
const copyNodes=all('[data-copy]');
for(const el of copyNodes) messages.it[el.dataset.copy]=el.textContent;
let resetShare;
$('#share').onclick=async()=>{
 const url='https://filippoandreoni.github.io/AltoSuite/';
 if(navigator.share){
   try {await navigator.share({title:'Alto Suite',url});return}
   catch(e){if(e.name==='AbortError')return}
 }
 try {
   await navigator.clipboard.writeText(url);
   $('#share').textContent=messages[choose.value].copied;
   clearTimeout(resetShare);
   resetShare=setTimeout(()=>$('#share').textContent=messages[choose.value].share,2400);
 } catch {window.prompt(messages[choose.value].copy,url)}
};
function translate(lang){
 copyNodes.forEach(el=>el.textContent=messages[lang][el.dataset.copy]);
 all('[data-size]').forEach(el=>el.textContent=Number(el.dataset.size).toLocaleString(lang));
 const t=translations[lang], [download,language,format,detected]=ui[lang];
 document.documentElement.lang=lang;
 for(const [i,name] of ['ClipBar','ToolBar'].entries()){
   all('img.wide[src*="'+name+'"]').forEach(img=>{
     const root=img.parentElement;
     let label=root.querySelector('span.wide');
     if(!label) {
       label=document.createElement('span');
       label.className='wide example';
       label.setAttribute('aria-hidden','true');
       const icon=new Image();
       icon.src='menu/'+name+'-icon.png';
       icon.alt='';
       label.append(icon,document.createElement('b'));
       root.append(label);
       img.hidden=true;
     }
     label.lastChild.textContent=examples[lang][i];
     root.style.setProperty('--wide','176px');
   });
 }
 choose.value=lang;
 nodes.forEach((n,i)=>n.innerHTML=t[i]);
 document.title='Alto Suite · '+t[0];
 $('meta[name=description]').content=t[1];
 choose.setAttribute('aria-label',language);
 $('legend').textContent=format;
 $('#chip').textContent=chip ? detected+' · '+chip : 'Apple Silicon + Intel';
 const action=lang==='de'?'Alto Suite laden':download+' Alto Suite';
 const primary=$('.primary');
 primary.lastChild.nodeValue=' '+action;
 primary.setAttribute('aria-label',action);
 all('article').forEach(a=>{
   const name=a.querySelector('h2').textContent;
   a.querySelectorAll('.preview img').forEach((img,i)=>{img.alt=name+' · '+t[2+i];img.setAttribute('aria-hidden',String(img.className!==document.body.dataset.mode))});
 });
}
choose.onchange=()=>{translate(choose.value);save('lang',choose.value)};
translate([saved('lang'),...(navigator.languages||[]).map(l=>l.slice(0,2))].find(l=>Object.hasOwn(ui,l))||'en');
$('fieldset').addEventListener('change',()=>all('article .preview img').forEach(img=>img.setAttribute('aria-hidden',String(img.className!==document.body.dataset.mode))));
macFamily(navigator,gpuName).then(f=>{chip=f;translate(choose.value)});
const comparison=document.createElement('dialog');
document.body.append(comparison);
$('.compat a').onclick=event=>{
  event.preventDefault();
  const t=translations[choose.value];
  const close=document.createElement('button');
  close.textContent='×';
  close.setAttribute('aria-label',({it:'Chiudi',en:'Close',fr:'Fermer',de:'Schließen'})[choose.value]);
  close.onclick=()=>comparison.close();
  comparison.replaceChildren(close);
  for(const a of all('article')){
    const name=a.querySelector('h2').textContent;
    const h=document.createElement('h2');
    h.textContent=name;
    comparison.append(h);
    for(const [i,mode] of ['wide','mid','icon'].entries()){
      const row=document.createElement('div');
      row.textContent=t[i+2];
      const p=a.querySelector('.preview').cloneNode(true);
      p.querySelectorAll('img,span').forEach(el=>{if(!el.closest('.'+mode))el.remove()});
      p.setAttribute('aria-hidden','true');
      row.append(p);
      comparison.append(row);
    }
  }
  comparison.showModal();
  comparison.scrollTop=0;
};
comparison.onclick=e=>{if(e.target===comparison)comparison.close()};
