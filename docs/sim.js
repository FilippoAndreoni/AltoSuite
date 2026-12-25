(() => {
  // Only fixed labels and synthetic values are rendered. Search text stays in the input and filters local examples.
  const sim = $('#sim'),
    bar = $('#statusbar'),
    panel = $('#panel'),
    stage = $('#stage');
  const names = ['StatBar', 'TokenBar', 'ClipBar', 'NetBar', 'ToolBar'];
  const accents = ['#ff6569', '#ff982f', '#ffdb42', '#52df90', '#b991ff'];
  const tabs = [
    ['Sistema', 'Energia'],
    ['Quote', 'Token'],
    ['Appunti', 'Deposito'],
    ['Rete', 'Consumi'],
    ['File', 'Utilità'],
  ];
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  let lang,
    active = 0,
    compact = false,
    step = 0,
    paused = reduced.matches;
  const T = (k) => (lang === 'it' ? k : (simWords[k]?.[lang] ?? k));
  const number = (n, d = 0) =>
    n.toLocaleString(lang, { minimumFractionDigits: d, maximumFractionDigits: d });
  const state = {
    tab: [0, 0, 0, 0, 0],
    metric: 0,
    ranking: [0, 0],
    power: 0,
    manual: 0,
    rpm: 2400,
    weekly: 0,
    period: 0,
    bits: 0,
    colors: false,
    visible: [true, true, true, true, false, false],
    favorites: false,
    private: false,
    query: '',
    days: 1,
    external: false,
    ping: 18,
    speed: '',
    tool: 0,
    quality: 78,
    notice: ['', '', '', '', ''],
  };
  const clips = [
    'Bozza pronta per la revisione',
    'https://developer.apple.com/design/',
    'let width = 1440',
    'Via Brera 28, Milano',
    '#77EBD6',
    'https://www.apple.com/',
    'macOS 14',
    'Alto Suite',
    '1920 × 1080',
    '⇧⌘V',
    'Milano Centrale',
    'UI Design',
  ].map((text, id) => ({ text, id, star: id === 1, kind: id === 2 ? 2 : [1, 5].includes(id) ? 1 : 0 }));
  const shelf = ['Layout-1.pdf', 'Layout-2.pdf', 'Layout-3.pdf'];
  const files = names.filter((_, i) => i !== 4).map((n) => n + '.png');
  const selection = new Set([0, 1]);
  const btn = (action, text, title = '', on = null, extra = '') =>
    `<button type="button" data-do="${action}" ${title ? 'aria-label="' + title + '" title="' + title + '"' : ''} ${on === null ? '' : 'aria-pressed="' + on + '"'} ${extra}>${text}</button>`;
  const off = (text, title = text) =>
    `<button disabled aria-label="${title}" title="${title} · ${T('Solo su Mac')}">${text}</button>`;
  const row = (a, b = '') => `<div class="line"><span>${a}</span><span>${b}</span></div>`;
  const card = (x) => '<div class="card">' + x + '</div>';
  const cap = (x) => '<div class="cap">' + x + '</div>';
  const seg = (key, items, val) =>
    '<div class="segments">' +
    items.map((s, i) => btn(key + ':' + i, T(s), '', val === i)).join('') +
    '</div>';
  const meter = (pct, color = 'var(--tone)') =>
    `<div class="meter" style="--fill:${color}"><i style="width:${pct}%"></i></div>`;
  const paths = {
    bars: 'M4 20v-6h3v6zM11 20V9h3v11zM18 20V4h3v16z',
    clip: 'M5 18H3V5h3m8 0h3v2M7 3h6v4H7zM8 10h8l5 5v7H8zM16 10v5h5',
    tools: 'M3 4l3-1 14 15-2 2L4 6zM4 18l5-5m6-4 2-2a5 5 0 0 1 4-5l-1 4 2 2-4 3h-2M11 16l-5 5-3-2z',

    cpu: 'M5 5h14v14H5z M9 9h6v6H9z M8 2v3m4-3v3m4-3v3M8 19v3m4-3v3m4-3v3M2 8h3m-3 4h3m-3 4h3M19 8h3m-3 4h3m-3 4h3',
    ram: 'M2 6h20v12H2z M5 4v2m4-2v2m4-2v2m4-2v2M5 18v2m4-2v2m4-2v2m4-2v2',
    fan: 'M12 12C3 8 10 -2 14 3Q17 7 12 12C16 3 26 10 21 14Q17 17 12 12C21 16 14 26 10 21Q7 17 12 12C8 21 -2 14 3 10Q7 7 12 12Z',
    temp: 'M9 14V5a3 3 0 0 1 6 0v9a5 5 0 1 1-6 0M12 10v8M17 6h3m-3 4h3',
    wave: 'M1 12h5l2-9 4 18 3-13 2 4h6',
    net: 'M7 21V3l-5 5M7 3l5 5M17 3v18l-5-5m5 5 5-5',
    lock: 'M5 10h14v11H5zM8 10V6a4 4 0 0 1 8 0v4',
    pin: 'M6 3h12l-3 4v5l5 4H4l5-4V7zM12 16v6',
    compact: 'M3 10h18v4H3zM12 1v6m-3-3 3 3 3-3M12 23v-6m-3 3 3-3 3 3',
    grid: 'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
    close: 'M5 5l14 14M19 5 5 19',
    refresh: 'M18 7a8 8 0 1 1-6-3h4m-3-3 3 3-3 3',
    wifi: 'M2 8Q12 0 22 8M5 12q7-6 14 0M8 16q4-3 8 0M12 20v.2',
  };
  const svg = (k) =>
    `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${paths[k]}"/></svg>`;
  const icon = (i) => `<img alt="" width="36" height="22" src="menu/${names[i]}-icon.png">`;
  const metrics = ['CPU', 'RAM', 'RPM', 'TEMP'];
  const symbols = ['cpu', 'ram', 'fan', 'temp'];
  const data = [18, 64, 1637, 46, 12.4, 2.1, 9];
  const history = data.map((v, i) =>
    Array.from({ length: 31 }, (_, k) =>
      k === 30
        ? v
        : v *
          (1 +
            (0.62 * Math.sin(k * 1.31 + i) + 0.5 * Math.cos(k * 0.73) + 0.35 * Math.sin(k * 4.03)) *
              [0.72, 0.04, 0.05, 0.04, 0.67, 0.65, 0.3][i]),
    ),
  );
  const limit = [100, 100, 7200, 100, 25, 5, 20];
  const value = (i) =>
    i === 6
      ? data[i] + ' W'
      : i < 4
        ? data[i] + ['%', '%', '', '°'][i]
        : number(data[i] * (state.bits ? 8 : 1), 1) + (state.bits ? ' Mb/s' : ' MB/s');
  const traffic = (i, f) =>
    number(data[i] * f * (state.bits ? 8 : 1), 1) + (state.bits ? ' Mb/s' : ' MB/s');
  const live = (i) => `<span data-live="${i}">${value(i)}</span>`;
  const points = (i) =>
    history[i].map((v, n) => n * 10 + ',' + (61 - 58 * Math.min(v / limit[i], 1))).join(' ');
  const graph = (i) =>
    `<svg class="graph" aria-hidden="true" viewBox="0 0 300 64" preserveAspectRatio="none" data-graph="${i}"><polygon points="0,64 ${points(i)} 300,64"/><polyline points="${points(i)}"/></svg>`;
  function advance() {
    step++;
    const next = [
      Math.round(20 + 12 * Math.sin(step * 0.85) + 6 * Math.sin(step * 2.7)),
      64 + Math.round(2 * Math.sin(step * 0.5)),
      state.manual ? state.rpm : Math.round(1620 + 92 * Math.cos(step * 0.43)),
      46 + Math.round(2 * Math.sin(step * 0.78)),
      11 + 6 * Math.sin(step * 1.33) + 4 * Math.cos(step * 0.9),
      2.3 + 1.6 * Math.cos(step * 1.52),
      9 + Math.round(2 * Math.sin(step * 0.39)),
    ];
    next.forEach((v, i) => {
      data[i] = v;
      history[i].shift();
      history[i].push(v);
    });
    sim.querySelectorAll('[data-live]').forEach((n) => (n.textContent = value(+n.dataset.live)));
    sim
      .querySelectorAll('[data-traffic]')
      .forEach((n) => (n.textContent = traffic(+n.dataset.traffic, +n.dataset.factor)));
    sim.querySelectorAll('[data-graph]').forEach((n) => {
      const pts = points(+n.dataset.graph);
      n.firstChild.setAttribute('points', '0,64 ' + pts + ' 300,64');
      n.lastChild.setAttribute('points', pts);
    });
    const fill = $('#current i');
    if (fill) fill.style.width = data[state.metric] + '%';
  }
  setInterval(() => {
    if (!document.hidden && !paused) advance();
  }, 2000);
  reduced.onchange = () => {
    paused = reduced.matches;
    note();
  };
  function note() {
    $('#demo-note').innerHTML =
      T('Simulazione con dati di esempio. Seleziona una barra.') +
      ' ' +
      btn('animate', paused ? '▶' : 'Ⅱ', T(paused ? 'Riprendi' : 'Pausa'));
  }
  function status(i) {
    const mode = document.body.dataset.mode,
      wide = mode === 'wide',
      mark = icon(i);
    if (mode === 'icon') return mark;
    if (i === 0)
      return metrics
        .concat(['BAT', 'W'])
        .map((m, k) =>
          state.visible[k]
            ? `<span class="reading">${wide ? (k < 4 ? svg(symbols[k]) : m) : '<b>' + m + '</b>'}${k < 4 ? live(k) : k === 4 ? '82%' : live(6)}</span>`
            : '',
        )
        .join('');
    const join = wide ? '　' : '<br>';
    if (i === 1) return mark + '<span>CX 52%' + join + 'CL 49%</span>';
    if (i === 3) return '<span>↓ ' + live(4) + join + '↑ ' + live(5) + '</span>';
    if (i === 2)
      return (
        mark +
        (state.private ? T('Pausa') : clips.length + (wide ? ' ' + T('appunti') : '')) +
        (wide ? ' · ' + shelf.length + ' ' + T('file') : '')
      );
    return (
      mark + files.length + (wide ? ' ' + T('file') + ' · ' + selection.size + ' ' + T('selezionati') : '')
    );
  }
  function place() {
    if (active === null) return;
    const strip = stage.getBoundingClientRect(),
      r = bar.querySelector('[aria-expanded=true]').getBoundingClientRect();
    const center = r.left + r.width / 2 - strip.left,
      left = Math.max(0, Math.min(strip.width - panel.offsetWidth, center - panel.offsetWidth / 2));
    panel.style.left = left + 'px';
    panel.style.setProperty('--tip', Math.min(panel.offsetWidth - 23, Math.max(23, center - left)) + 'px');
  }
  function menu() {
    bar.innerHTML =
      '<span class="finder" aria-hidden="true">' +
      (/Mac|iPhone|iPad/.test(navigator.platform) ? '　' : '') +
      'Finder</span>' +
      [4, 2, 0, 1, 3]
        .map((i) =>
          btn(
            'open:' + i,
            status(i),
            names[i],
            null,
            `aria-expanded="${active === i}" aria-controls="panel" class="s${i}"`,
          ),
        )
        .join('') +
      '<span class="clock" aria-hidden="true">' +
      svg('wifi') +
      ' 11:52</span>';
    bar.classList.toggle('colored', state.colors);
    bar.setAttribute('aria-label', T('Barra dei menu'));
    place();
  }
  new ResizeObserver(place).observe(stage);
  function stats() {
    if (state.tab[0] === 1)
      return (
        seg('power', ['Consumi', 'Salute batteria'], state.power) +
        card(
          state.power
            ? row(T('Capacità massima'), '96%') +
                row(T('Condizione'), T('Normale')) +
                row(T('Cicli di carica'), '123') +
                row(T('Tensione'), '12 V')
            : row('<strong>82%</strong>', T('Flusso batteria') + '　' + live(6)) +
                graph(6) +
                row(T('Temperatura batteria'), '31 °C') +
                row(T('Risparmio energetico'), T('Disattivato')),
        ) +
        off(T('Apri impostazioni Batteria'))
      );
    const i = state.metric;
    const tiles =
      '<div class="tiles">' +
      metrics
        .map((m, k) =>
          btn(
            'metric:' + k,
            '<b>' + svg(symbols[k]) + m + '</b><strong>' + live(k) + '</strong>' + graph(k),
            '',
            k === i,
          ),
        )
        .join('') +
      '</div>';
    if (compact) return tiles;
    let detail = row(
      '<b>' + svg(symbols[i]) + [...metrics.slice(0, 2), T('Ventola'), T('Temperature')][i] + '</b>',
      i < 2
        ? (i ? number(5.1, 1) + ' / 8 GB' : 'Apple M1') + seg('rank', ['Grafico', 'App'], state.ranking[i])
        : i === 2
          ? T(state.manual ? 'Manuale' : 'Automatico')
          : T('Media dei sensori'),
    );
    if (i < 2 && state.ranking[i])
      detail += ['Safari', 'Xcode', 'Finder', 'Mail']
        .map(
          (n, k) =>
            row(n, i ? [940, 722, 243, 92][k] + ' MB' : number([7.1, 3.8, 1.2, 0.6][k], 1) + '%') +
            meter([85, 57, 32, 14][k]),
        )
        .join('');
    else {
      detail += row(
        '<strong>' + live(i) + '</strong> ' + (i < 2 ? T('in uso') : i === 2 ? 'rpm' : 'CPU'),
        [live(3) + 'C', T('Normale'), 'Max 7200 rpm', T('Core più caldo') + ' 50 °C'][i],
      );
      if (i < 2) detail += '<div id="current">' + meter(data[i]) + '</div>';
      detail += graph(i);
      detail += [
        row(T('8 core'), '▂ ▃ ▄ ▂ ▅ ▂ ▃ ▂'),
        row(
          T('Cablata') + ' ' + number(1.4, 1) + ' GB',
          T('Compressa') + ' ' + number(0.4, 1) + ' GB　Swap 0 GB',
        ),
        seg('manual', ['Automatico', 'Manuale'], state.manual) +
          (state.manual
            ? '<input type="range" min="0" max="7200" step="100" data-rpm aria-label="RPM" value="' +
              state.rpm +
              '">'
            : ''),
        row('GPU 42 °C', T('Batteria') + ' 31 °C　Wi-Fi 35 °C'),
      ][i];
    }
    return cap(T('ULTIMI 60 SECONDI')) + tiles + card(detail);
  }
  function tokens() {
    const tokenTab = state.tab[1];
    function quota(p, label, reset, rate) {
      return (
        '<div class="quota">' +
        row('<strong>' + p + '%</strong> ' + T(label), T('Rinnovo') + ' ' + reset) +
        meter(p) +
        number(rate, 2) +
        ' ' +
        T('punti %/h · Entro la quota al rinnovo') +
        '</div>'
      );
    }
    return (
      (compact
        ? ''
        : tokenTab
          ? seg('weekly', ['Oggi · ore', 'Ultimi 7 giorni'], state.weekly)
          : cap(T('QUOTA UTILIZZATA'))) +
      [0, 1]
        .map((i) => {
          const title = row(
            '<b>' + (i ? '☀　Claude Code' : '‹/›　Codex') + '</b>',
            (i ? number(612.44, 2) + ' ' + T('mila') : number(1.17, 2) + ' ' + T('mln')) +
              ' ' +
              T('Oggi').toLowerCase(),
          );
          if (compact) return card(title + meter(i ? 49 : 52));
          if (tokenTab) {
            const series = state.weekly
              ? [5, 9, 3, 7, 10, 6, 8]
              : [0, 0, 0, 1, 0, 0, 1, 0, 3, 5, 7, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
            return card(
              title +
                '<div class="histogram">' +
                series
                  .map((v, k) => {
                    const count = (v ? v + i : 0) * (state.weekly ? 100000 : i ? 30622 : 58400);
                    return (
                      '<i style="height:' +
                      (v ? (v + i) * 8 : 1) +
                      '%" title="' +
                      (state.weekly ? k + 1 : k) +
                      ' · ' +
                      number(count) +
                      '"></i>'
                    );
                  })
                  .join('') +
                '</div>' +
                row(state.weekly ? '1' : '00:00', state.weekly ? '7' : '23:00'),
            );
          }
          return card(
            title +
              (i
                ? quota(26, 'su 5 ore', '13:52', 12) + quota(49, 'su 7 giorni', '+3d 20:52', 0.4)
                : quota(52, 'su 7 giorni', '+2d 12:52', 0.4)) +
              '<span class="source">●　' +
              (i ? 'Claude CLI' : 'Codex RPC') +
              ' · 11:51</span>',
          );
        })
        .join('')
    );
  }
  function clipRows() {
    const list = clips.filter(
      (c) => (!state.favorites || c.star) && T(c.text).toLowerCase().includes(state.query.toLowerCase()),
    );
    return (
      list
        .map(
          (c) =>
            '<div class="clip">' +
            btn(
              'copy:' + c.id,
              '<i>' +
                ['☰', '↗', '‹/›'][c.kind] +
                '</i><span>' +
                T(c.text) +
                '<small>' +
                T(['Testo', 'Link', 'Codice'][c.kind]) +
                ' · ' +
                (c.id ? c.id * c.id * 2 + ' min' : T('Ora')) +
                '</small></span>',
              T('Copia') + ' ' + T(c.text),
            ) +
            btn('star:' + c.id, c.star ? '★' : '☆', T('Preferiti') + ' ' + T(c.text), c.star) +
            btn('delete:' + c.id, '×', T('Elimina') + ' ' + T(c.text)) +
            '</div>',
        )
        .join('') || T('Nessun risultato')
    );
  }
  function clipboard() {
    if (state.tab[2] === 1)
      return (
        cap(T('Deposito')) +
        card(
          shelf.map((f, i) => row(f, btn('remove:' + i, '×', T('Rimuovi') + ' ' + f))).join('') ||
            T('Vuoto'),
        ) +
        btn('add', '＋ ' + T('Aggiungi file'))
      );
    return (
      '<div class="search"><input type="search" autocomplete="off" spellcheck="false" aria-label="' +
      T('Cerca negli appunti') +
      '" placeholder="' +
      T('Cerca negli appunti') +
      '">' +
      btn('favorites', state.favorites ? '★' : '☆', T('Preferiti'), state.favorites) +
      '</div><div class="list">' +
      clipRows() +
      '</div>'
    );
  }

  function network() {
    if (state.tab[3] === 1) {
      const p = state.period,
        down = [0, 2.3, 17.4, 78.6][p],
        up = [0, 0.425, 3.8, 14.7][p];
      const amount = (n, f) =>
        p
          ? number((n ? up : down) * f, 2) + ' GB'
          : '<span data-traffic="' + (4 + n) + '" data-factor="' + f + '">' + traffic(4 + n, f) + '</span>';
      return (
        seg('period', ['Ora', 'Oggi', '7 giorni', '30 giorni'], p) +
        card(row('↓ ' + (p ? amount(0, 1) : live(4)), '↑ ' + (p ? amount(1, 1) : live(5)))) +
        cap(T('App')) +
        card(
          ['Safari', 'Xcode', 'Mail', 'Music']
            .map((n, k) =>
              row(
                n,
                '↓ ' +
                  amount(0, [0.45, 0.32, 0.13, 0.1][k]) +
                  '　↑ ' +
                  amount(1, [0.28, 0.34, 0.31, 0.07][k]),
              ),
            )
            .join(''),
        )
      );
    }
    return (
      (compact ? '' : cap(row(T('ULTIMI 60 SECONDI'), T('Oggi') + '　' + number(2.7, 1) + ' GB'))) +
      '<div class="speeds">' +
      [4, 5]
        .map((i) =>
          card(
            cap(i === 4 ? '↙ ' + T('DOWNLOAD') : '↗ ' + T('UPLOAD')) +
              '<strong>' +
              live(i) +
              '</strong>' +
              graph(i),
          ),
        )
        .join('') +
      '</div>' +
      (compact
        ? ''
        : card(
            row('<b>' + svg('wifi') + ' Wi-Fi</b>', '−51 dBm') +
              row('5 GHz　' + T('Canale') + ' 36', '866 Mb/s') +
              '<hr>' +
              row(T('IP locale'), '192.168.1.24') +
              row(T('IP pubblico'), state.external ? '203.0.113.8' : btn('ip', T('Mostra'))),
          ) +
          card(
            row('↯　' + state.ping + ' ms', btn('ping', 'Ping') + btn('speed', T('Speed test'))) +
              state.speed,
          ))
    );
  }
  const actions = ['JPEG', 'PNG', 'WebP', 'PDF', 'Ridimensiona', 'Comprimi foto'];
  function estimate() {
    return (
      state.quality + '% · ≈ ' + number((selection.size || files.length) * state.quality * 1.6) + ' KB'
    );
  }
  function tools() {
    if (state.tab[4] === 1)
      return (
        seg('tool', ['Testo', 'QR', 'Colori', 'Unità'], state.tool) +
        card(
          [
            row('Alto Suite', btn('text', T('Copia'))),
            row('QR', off(T('Copia QR'))),
            row('<b style="color:#77ebd6">■ #77EBD6</b>', btn('color', T('Copia'))),
            row('1 km', btn('unit', state.unit ? '1 000 m　⇄' : '100 000 cm　⇄')),
          ][state.tool],
        )
      );
    return (
      btn('add', '⊕<br>' + T('Aggiungi altri file'), '', null, 'class="drop"') +
      '<div class="files">' +
      files
        .map((f, i) =>
          btn('select:' + i, (selection.has(i) ? '◉　' : '○　') + '◩　' + f, '', selection.has(i)),
        )
        .join('') +
      '</div>' +
      row(
        T('Ordine dall’alto in basso'),
        btn('all', T(selection.size ? 'Deseleziona' : 'Seleziona tutto')),
      ) +
      cap(T('Azioni')) +
      '<div class="actions">' +
      actions.map((a, i) => btn('act:' + i, '◫　' + T(a), '', state.action === i)).join('') +
      '</div>' +
      (state.action === 5
        ? row(
            T('Qualità') + ' <output>' + estimate() + '</output>',
            '<input type="range" min="10" max="100" data-quality aria-label="' +
              T('Qualità') +
              '" value="' +
              state.quality +
              '">',
          ) + btn('export', T('Esporta'))
        : '')
    );
  }
  function settings() {
    const options = [
      () =>
        '<div class="checks">' +
        ['CPU', 'RAM', 'Ventola', 'CPU °C', 'Carica', 'Potenza']
          .map((s, k) => btn('visible:' + k, (state.visible[k] ? '☑ ' : '☐ ') + T(s), '', state.visible[k]))
          .join('') +
        '</div>' +
        btn('colors', T('Colori'), '', state.colors) +
        off(T('Apri Monitoraggio Attività')),
      () =>
        off(T('Configura Codex e Claude Code…')) +
        off(T('Avvisi all’80%, 90% e 100%')) +
        off(T('Aggiorna le quote automaticamente')) +
        off('API Anthropic'),
      () =>
        btn('privacy', T('Modalità privata · sospendi raccolta'), '', state.private) +
        cap(T('Conserva per')) +
        seg('days', ['24 ore', '7 giorni', '30 giorni'], state.days) +
        off('⇧⌘V') +
        off(T('App escluse')),
      () => cap(T('Velocità')) + seg('bits', ['Byte/s', 'Bit/s'], state.bits),
      () => off(T('Apri trascinando sull’icona')),
    ];
    return (
      cap(T('Aspetto nella barra')) +
      seg(
        'mode',
        ['Estesa', 'Media', 'Solo icona'],
        ['wide', 'mid', 'icon'].indexOf(document.body.dataset.mode),
      ) +
      card(options[active]() + off('Alto Suite')) +
      T('Solo su Mac') +
      ' · ' +
      T('Controlli disattivati')
    );
  }
  function render(focus) {
    const scroll = panel.querySelector('.list,.files')?.scrollTop || 0;
    panel.hidden = active === null;
    panel.classList.toggle('short', compact);
    if (panel.hidden) {
      panel.replaceChildren();
      menu();
      return;
    }
    const i = active,
      tab = state.tab[i],
      name = names[i];
    panel.setAttribute('aria-label', name);
    panel.style.setProperty('--tone', accents[i]);
    panel.style.setProperty('--tab', ['#c62839', '#ff982f', '#ffdb42', '#52df90', '#7738d6'][i]);
    panel.style.setProperty('--text', [0, 4].includes(i) ? 'white' : '#151515');
    const add = i === 4 || (i === 2 && tab === 1);
    const primary = add
      ? btn('add', '＋', T('Aggiungi file'))
      : i === 2
        ? off('▣', T('Importa appunto corrente'))
        : btn('refresh', svg('refresh'), T('Aggiorna'));
    const title =
      '<div class="heading">' +
      svg(['wave', 'bars', 'clip', 'net', 'tools'][i]) +
      '<h3>' +
      name +
      '</h3>' +
      primary +
      off(svg('lock'), T('Sblocca lo spostamento')) +
      off(svg('pin'), T('Tieni in primo piano')) +
      btn('compact', svg('compact'), T(compact ? 'Espandi' : 'Riduci')) +
      btn('close', svg('close'), T('Nascondi')) +
      '</div>';
    const body = tab === 2 ? settings() : [stats, tokens, clipboard, network, tools][i]();
    const status =
      i === 2
        ? tab === 1
          ? shelf.length + ' ' + T('file')
          : state.private
            ? T('Privata')
            : clips.length + ' / 100 · ' + T('Clic per copiare')
        : i === 4
          ? selection.size + ' ' + T('selezionati') + ' · ' + T('Solo copie')
          : T('Lettura locale') + ' · 11:52';
    panel.innerHTML =
      title +
      (compact ? '' : seg('tab', [...tabs[i], 'Impostazioni'], tab)) +
      '<div class="panel-body">' +
      body +
      '</div><div class="bottom"><span role="status">' +
      (state.notice[i] || status) +
      '</span>' +
      (i === 2 ? btn('privacy', T(state.private ? 'Riprendi' : 'Pausa')) : '') +
      off(svg('grid'), 'Alto Suite') +
      off(T('Esci'), 'Alto Suite · ' + T('Esci')) +
      '</div>';
    const search = panel.querySelector('input[type=search]');
    if (search) search.value = state.query;
    const list = panel.querySelector('.list,.files');
    if (list) list.scrollTop = scroll;
    menu();
    if (focus) sim.querySelector('[data-do="' + focus + '"]')?.focus({ preventScroll: true });
  }
  function show(index) {
    active = index;
    compact = false;
    render('open:' + index);
  }
  function close(refocus) {
    const i = active;
    active = null;
    render();
    if (refocus) bar.querySelector('.s' + i)?.focus({ preventScroll: true });
  }
  const simulated = () => T('Simulazione') + ' · ';
  let added = 3;
  sim.addEventListener('click', (e) => {
    const button = e.target.closest('button[data-do]');
    if (!button) return;
    const key = button.dataset.do,
      [op, n] = key.split(':'),
      k = Number(n),
      s = state,
      i = active;
    if (op === 'animate') {
      paused = !paused;
      note();
      $('#demo-note button').focus({ preventScroll: true });
      return;
    }
    if (op === 'open') {
      if (i === k) close(true);
      else show(k);
      return;
    }
    if (op === 'close') {
      close(true);
      return;
    }
    let message = '',
      focus = key;
    switch (op) {
      case 'tab':
        s.tab[i] = k;
        break;
      case 'compact':
        compact = !compact;
        if (compact) s.tab[i] = 0;
        break;
      case 'refresh':
        advance();
        message = simulated() + T('Aggiornato');
        break;
      case 'mode':
        $('fieldset input[value="' + ['wide', 'mid', 'icon'][k] + '"]').click();
        break;
      case 'metric':
        s.metric = k;
        compact = false;
        break;
      case 'rank':
        s.ranking[s.metric] = k;
        break;
      case 'manual':
      case 'period':
      case 'power':
      case 'bits':
      case 'days':
      case 'weekly':
      case 'tool':
        s[op] = k;
        if (op === 'manual') advance();
        break;
      case 'visible':
        if (s.visible[k] && s.visible.filter(Boolean).length === 1) message = T('Almeno una voce');
        else s.visible[k] = !s.visible[k];
        break;
      case 'favorites':
      case 'colors':
      case 'unit':
        s[op] = !s[op];
        break;
      case 'privacy':
        s.private = !s.private;
        break;
      case 'copy':
      case 'text':
      case 'color':
        message = simulated() + T('Copiato');
        break;
      case 'star': {
        const c = clips.find((c) => c.id === k);
        c.star = !c.star;
        if (s.favorites) focus = 'favorites';
        break;
      }
      case 'delete':
        clips.splice(
          clips.findIndex((c) => c.id === k),
          1,
        );
        message = T('Eliminato');
        focus = 'favorites';
        break;
      case 'remove':
        shelf.splice(k, 1);
        focus = 'add';
        break;
      case 'add':
        if (i === 4) s.tab[i] = 0;
        if (i === 2) {
          shelf.unshift('Layout-' + ++added + '.pdf');
        } else {
          files.push('Alto-' + ++added + '.png');
          selection.add(files.length - 1);
        }
        message = T('File aggiunto');
        break;
      case 'ip':
        s.external = true;
        focus = 'ping';
        message = simulated() + '203.0.113.8';
        break;
      case 'ping':
        s.ping = s.ping === 18 ? 13 : 18;
        message = simulated() + s.ping + ' ms';
        break;
      case 'speed':
        s.speed = s.speed.includes('186') ? '↓ 204 Mb/s　↑ 47 Mb/s' : '↓ 186 Mb/s　↑ 42 Mb/s';
        message = simulated() + T('Completato');
        break;
      case 'select':
        s.action = null;
        if (selection.has(k)) selection.delete(k);
        else selection.add(k);
        break;
      case 'all':
        s.action = null;
        if (selection.size) selection.clear();
        else files.forEach((_, j) => selection.add(j));
        break;
      case 'act':
        s.action = k;
        if (k === 5) break;
      case 'export': {
        const count = selection.size || files.length;
        message =
          simulated() +
          T('Completato') +
          ' · ' +
          count +
          ' ' +
          T(actions[s.action]) +
          (s.action === 5 ? ' · ' + estimate() : '');
        break;
      }
    }
    s.notice[i] = message;
    render(focus);
  });
  panel.addEventListener('input', (e) => {
    const el = e.target;
    if (el.type === 'search') {
      state.query = el.value;
      panel.querySelector('.list').innerHTML = clipRows();
      panel.querySelector('.list').scrollTop = 0;
    }
    if (el.hasAttribute('data-rpm')) {
      state.rpm = +el.value;
      advance();
    }
    if (el.hasAttribute('data-quality')) {
      state.quality = +el.value;
      panel.querySelector('output').textContent = estimate();
    }
  });
  $('fieldset').addEventListener('change', () => {
    render();
  });
  function localize() {
    lang = choose.value;
    note();
    render();
    all('.launch').forEach((b) => b.setAttribute('aria-label', T('Apri') + ' ' + b.textContent));
  }
  choose.addEventListener('change', localize);
  all('.launch').forEach(
    (b, i) =>
      (b.onclick = () => {
        show(i);
        bar.scrollIntoView({ block: 'start' });
      }),
  );
  document.addEventListener('click', (e) => {
    if (
      active !== null &&
      !e
        .composedPath()
        .some(
          (el) =>
            el === panel ||
            el === bar ||
            el === choose ||
            el.tagName === 'FIELDSET' ||
            el.id === 'demo-note' ||
            el.classList?.contains('launch'),
        )
    )
      close(false);
  });
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && active !== null && !$('dialog').open) close(true);
  });
  localize();
})();
