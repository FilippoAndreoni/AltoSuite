const $ = s => document.querySelector(s);
const all = s => Array.from(document.querySelectorAll(s));
const choose = $('select');
const themes = all('[data-theme]');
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
function style(name) {
  document.body.dataset.style=name;
  themes.forEach(t=>t.setAttribute('aria-pressed',String(t.dataset.theme===name)));
}
themes.forEach(t=>t.onclick=()=>{
  style(t.dataset.theme);
  save('style',t.dataset.theme);
  if (!matchMedia('(prefers-reduced-motion: reduce)').matches)
    $('main').animate([{opacity:.55,transform:'translateY(7px)'},{opacity:1,transform:'none'}],{duration:280,easing:'ease-out'});
});
style(themes.find(t=>t.dataset.theme===saved('style'))?.dataset.theme || 'alba');
all('article .preview').forEach(p=>{
  const copy=p.cloneNode(true);
  $('.bar').append(copy);
  for(const img of p.children){
    function measure(){
      for(const node of [p,copy]) {
        if (img.className === 'wide' && node.querySelector('.example')) continue;
        node.style.setProperty('--'+img.className,img.naturalWidth/2+'px');
      }
    }
    if(img.complete) measure(); else img.onload=measure;
  }
});
all('input').forEach(r=>{
  if(r.value===saved('mode')) r.checked=true;
  r.onchange=()=>{document.body.dataset.mode=r.value;save('mode',r.value)};
});
document.body.dataset.mode=$('input:checked').value;
const nodes=all('h1,.intro p,label span,.compat a,.summary p,.note,summary,details p,footer a');
const translations={
  it:nodes.map(n=>n.innerHTML),
  en:[
    'Your Mac at a glance.','Five free, open-source menu bar apps for Mac. Pick just the ones you need.',
    'Expanded','Medium','Icon only','Compare all 15 views ↗',
    'Monitor CPU, memory, temperature, fan speed and battery. See which apps use the most resources.',
    'Track usage, quotas and reset times for Codex and Claude Code.',
    'Press ⇧⌘V for clipboard history or drag files to the temporary shelf.',
    'See live network traffic and compare data usage by app today and over 7 or 30 days.',
    'Compress photos and videos, merge PDFs and extract text from images on your Mac.',
    'Previews use sample data. Choose a format for each app and hold ⌘ while dragging to reorder icons.',
    'Installation and updates',
    'Open the DMG, drag the app to Applications, eject the disk and launch the app from Applications. Quit AltoBar before switching to StatBar.',
    'All five apps are in beta, signed with Developer ID and distributed in Apple-notarized DMGs. Each download supports Intel and Apple Silicon. Chip detection runs in your browser. Testing on a physical Intel Mac is pending.',
    'Launch at login and automatic updates are on by default. Change these in each app’s settings. Open ⓘ to uninstall.',
    'Features, requirements and privacy',
    '<b>StatBar</b> shows the sensors available on your Mac. CPU and memory rankings update only while visible. Experimental manual fan control is limited to the 13-inch 2020 MacBook Pro M1 with one fan.',
    '<b>TokenBar</b> reads local logs. Sign in to Codex or Claude Code in the corresponding command-line tool to update quotas. Either one works.',
    '<b>ClipBar</b> starts paused. Enable history to save copies locally. Pause before copying sensitive data. The shelf clears when you quit.',
    '<b>NetBar</b> keeps app names, identifiers and daily usage on your Mac for 30 days, starting at first launch. App estimates include all interfaces. Ping, public IP and speed tests contact Cloudflare, ipify and Apple respectively, only on request.',
    '<b>ToolBar</b> processes files locally and saves new copies. Estimates for long videos use a sample.',
    'Beta 1.4.2 · Release notes ↗'
  ],
  fr:[
    'Votre Mac en un clin d’œil.','Cinq apps gratuites et open source pour la barre des menus. Choisissez celles qui vous servent.',
    'Étendu','Moyen','Icône seule','Comparer les 15 vues ↗',
    'Surveillez processeur, mémoire, température, ventilateur et batterie. Repérez les apps les plus gourmandes.',
    'Suivez la consommation, les quotas et leur renouvellement dans Codex et Claude Code.',
    'Ouvrez l’historique avec ⇧⌘V ou glissez des fichiers dans le dépôt temporaire.',
    'Suivez le trafic en direct et comparez la consommation par app du jour, sur 7 ou 30 jours.',
    'Compressez photos et vidéos, fusionnez des PDF et extrayez le texte des images sur votre Mac.',
    'Les aperçus utilisent des exemples. Choisissez un format par app et maintenez ⌘ en faisant glisser les icônes pour les réorganiser.',
    'Installation et mises à jour',
    'Ouvrez le DMG, glissez l’app dans Applications, éjectez le disque et ouvrez l’app depuis Applications. Quittez AltoBar avant de passer à StatBar.',
    'Les cinq apps bêta sont signées avec Developer ID et distribuées dans des DMG notariés par Apple. Chaque app prend en charge Intel et Apple Silicon. La détection se fait dans le navigateur. Les tests sur un Mac Intel physique restent à effectuer.',
    'Le lancement à la connexion et les mises à jour automatiques sont activés par défaut. Modifiez ces options dans les réglages. Ouvrez ⓘ pour désinstaller.',
    'Fonctions, configuration et confidentialité',
    '<b>StatBar</b> affiche les capteurs disponibles. Les classements CPU et RAM sont actualisés uniquement à l’écran. Le contrôle manuel expérimental du ventilateur est réservé au MacBook Pro M1 13 pouces de 2020 à un ventilateur.',
    '<b>TokenBar</b> lit les journaux locaux. Connectez-vous à Codex ou Claude Code dans le terminal pour actualiser les quotas. Un seul outil suffit.',
    '<b>ClipBar</b> démarre en pause. Activez l’historique pour enregistrer les copies sur le Mac. Suspendez-le avant de copier des données sensibles. Le dépôt se vide à la fermeture.',
    '<b>NetBar</b> conserve sur le Mac les noms, identifiants et volumes quotidiens par app pendant 30 jours à partir du premier lancement. Les estimations incluent toutes les interfaces. Ping, IP publique et test de débit contactent respectivement Cloudflare, ipify et Apple à votre demande.',
    '<b>ToolBar</b> traite les fichiers localement et crée des copies. Les estimations des vidéos longues utilisent un échantillon.',
    'Bêta 1.4.2 · Notes de version ↗'
  ],
  de:[
    'Dein Mac auf einen Blick.','Fünf kostenlose Open-Source-Apps für die Menüleiste. Wähle die Apps, die du brauchst.',
    'Erweitert','Mittel','Nur Symbol','Alle 15 Ansichten vergleichen ↗',
    'Prüfe CPU, RAM, Temperatur, Lüfter und Akku. Sieh, welche Apps am meisten verbrauchen.',
    'Verfolge Verbrauch, Kontingente und Rücksetzzeiten für Codex und Claude Code.',
    'Öffne den Verlauf mit ⇧⌘V oder ziehe Dateien in die temporäre Ablage.',
    'Sieh den Datenverkehr live und vergleiche die Nutzung je App für heute, 7 oder 30 Tage.',
    'Komprimiere Fotos und Videos, verbinde PDFs und extrahiere Text aus Bildern auf deinem Mac.',
    'Die Vorschau zeigt Beispieldaten. Wähle das Format für jede App und halte beim Verschieben der Symbole ⌘ gedrückt.',
    'Installation und Updates',
    'Öffne die DMG-Datei, ziehe die App in Programme, wirf das Volume aus und öffne die App aus Programme. Beende AltoBar vor dem Wechsel zu StatBar.',
    'Alle fünf Beta-Apps sind mit Developer ID signiert und die DMG-Dateien von Apple notarisiert. Jeder Download unterstützt Intel und Apple Silicon. Die Erkennung erfolgt im Browser. Der Test auf einem echten Intel-Mac steht noch aus.',
    'Start bei Anmeldung und automatische Updates sind standardmäßig aktiv. Du kannst sie in den Einstellungen jeder App deaktivieren. Öffne ⓘ zum Deinstallieren.',
    'Funktionen, Voraussetzungen und Datenschutz',
    '<b>StatBar</b> zeigt die verfügbaren Sensoren. Die CPU- und RAM-Listen werden nur aktualisiert, wenn sie sichtbar sind. Die experimentelle Lüftersteuerung ist auf das MacBook Pro M1 von 2020 mit 13 Zoll und einem Lüfter beschränkt.',
    '<b>TokenBar</b> liest lokale Protokolle. Melde dich für die Kontingente im Terminal bei Codex oder Claude Code an. Ein Tool reicht aus.',
    '<b>ClipBar</b> startet pausiert. Aktiviere den Verlauf für lokale Kopien und pausiere ihn vor dem Kopieren sensibler Daten. Die Ablage wird beim Beenden geleert.',
    '<b>NetBar</b> speichert ab dem ersten Start App-Namen, Kennungen und Tageswerte 30 Tage auf dem Mac. Die Schätzungen umfassen alle Schnittstellen. Ping, öffentliche IP und Geschwindigkeitstest kontaktieren nur auf Anfrage Cloudflare, ipify bzw. Apple.',
    '<b>ToolBar</b> verarbeitet Dateien lokal und erstellt Kopien. Schätzungen für lange Videos beruhen auf einer Stichprobe.',
    'Beta 1.4.2 · Versionshinweise ↗'
  ]
};
const ui={
 it:['Scarica','Lingua','Stile del sito','Formato anteprime','Mac rilevato'],
 en:['Download','Language','Site style','Preview size','Detected Mac'],
 fr:['Télécharger','Langue','Style du site','Format des aperçus','Mac détecté'],
 de:['Laden','Sprache','Website-Stil','Vorschauformat','Erkannter Mac']
};
let chip='';
const examples={
  it:['12 appunti · 3 file','4 file · 2 selezionati'],
  en:['12 clips · 3 files','4 files · 2 selected'],
  fr:['12 copies · 3 fichiers','4 fichiers · 2 choisis'],
  de:['12 Kopien · 3 Dateien','4 Dateien · 2 markiert']
};
function translate(lang){
 const t=translations[lang], [download,language,theme,format,detected]=ui[lang];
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
 document.title='AltoSuite · '+t[0];
 $('meta[name=description]').content=t[1];
 choose.setAttribute('aria-label',language);
 $('nav').setAttribute('aria-label',theme);
 $('legend').textContent=format;
 $('#chip').textContent=chip ? detected+' · '+chip : 'Apple Silicon + Intel';
 all('article').forEach(a=>{
   const name=a.querySelector('h2').textContent;
   const link=a.querySelector('.get');
   link.lastChild.nodeValue=' '+download;
   link.setAttribute('aria-label',download+' '+name);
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
