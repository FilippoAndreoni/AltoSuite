import SwiftUI

struct Panel: View {
  @ObservedObject var m: Shelf
  @ObservedObject var state: PanelState
  @AppStorage("openOnDrag") var openOnDrag = true
  @State private var job: Job?
  @State private var options = Options()
  @State private var color = "#8050DB"
  var jobs: [Job] { Job.allCases.filter { $0.available(m.chosen) } }
  var body: some View {
    Chrome(state: state, title: "ToolBar", icon: symbol, busy: m.busy, refresh: { m.pick() }) {
      if !state.compact { BarTabs(selection: $m.tab) }
      if state.compact || m.tab == 0 {
        if let job, !state.compact {
          detail(job)
        } else {
          FilePanel(m: m, state: state)
          if !state.compact && !m.files.isEmpty { actions }
        }
      } else if m.tab == 1 {
        Utilities(m: m, section: $m.utility, text: $m.text, color: $color)
      } else {
        MenuStylePicker()
        Toggle(NSLocalizedString("Apri trascinando sull’icona", comment: ""), isOn: $openOnDrag)
        AppPreferences()
        Text(
          NSLocalizedString(
            "I file e il testo restano in memoria fino all’uscita. Le copie esportate rimangono nella cartella scelta.",
            comment: "")
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      if !state.compact {
        Footer(
          label: m.tab == 0
            ? m.label + NSLocalizedString(" · Solo copie", comment: "")
            : NSLocalizedString("Elaborazione locale", comment: ""))
      }
    }.onChange(of: m.busy) { _, _ in m.changed() }
      .onChange(of: m.files) { _, _ in job = nil }
      .onChange(of: m.selection) { _, _ in
        job = nil
        m.changed()
      }
  }
  var actions: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Text(
          m.selection.isEmpty
            ? NSLocalizedString("AZIONI · TUTTI I FILE", comment: "")
            : NSLocalizedString("AZIONI · SELEZIONE", comment: "")
        ).section()
        Spacer()
        if jobs.count > 6 {
          Label(NSLocalizedString("Scorri", comment: ""), systemImage: "arrow.down").font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      ScrollView {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
          ForEach(jobs, id: \.self) { item in
            Button {
              options = Options()
              m.message = ""
              if [Job.mask, .resize, .rename, .extract, .small, .shrink].contains(item) {
                job = item
              } else {
                m.export(item)
              }
            } label: {
              HStack(spacing: 6) {
                Image(systemName: item.icon).foregroundStyle(brand).frame(width: 17)
                Text(NSLocalizedString(item.rawValue, comment: "")).font(.callout.weight(.medium))
                  .lineLimit(1).minimumScaleFactor(
                    0.82)
              }.frame(height: 16).card(10).contentShape(Rectangle())
            }.buttonStyle(.plain)
              .help(
                item == .gif
                  ? NSLocalizedString("Primi 5 secondi · 480 px", comment: "")
                  : item == .frame
                    ? NSLocalizedString("PNG a metà video", comment: "")
                    : item == .merge || item == .album
                      ? NSLocalizedString("Ordine dall’alto in basso", comment: "")
                      : NSLocalizedString("Scegli una cartella per le copie", comment: ""))
          }
        }
      }.frame(height: CGFloat(min(3, (jobs.count + 1) / 2)) * 43 - 7)
    }.disabled(m.busy)
  }
  func detail(_ job: Job) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(NSLocalizedString(job.rawValue, comment: "")).font(.headline)
      if job == .shrink || job == .small {
        Compression(job: job, urls: m.chosen, options: $options)
      } else if job == .mask {
        if let u = m.chosen.first, let img = NSImage(contentsOf: u) {
          MaskView(image: img, boxes: $options.masks)
        } else {
          Text(NSLocalizedString("Immagine non leggibile", comment: ""))
        }
      } else if job == .resize {
        Picker(NSLocalizedString("Lato lungo massimo", comment: ""), selection: $options.edge) {
          ForEach([640, 1024, 1600, 2048, 3840], id: \.self) { Text("\($0) px").tag($0) }
        }
        Text(NSLocalizedString("Copia PNG in proporzione, senza ingrandire.", comment: ""))
      } else if job == .rename {
        TextField(NSLocalizedString("Prefisso", comment: ""), text: $options.prefix)
        Text(options.prefix + "-001, " + options.prefix + "-002…")
      } else {
        TextField(NSLocalizedString("Pagine", comment: ""), text: $options.pages)
        Text(NSLocalizedString("Usa virgole e intervalli, per esempio 1,3-5.", comment: ""))
      }
      HStack {
        Button(NSLocalizedString("Indietro", comment: "")) { self.job = nil }
        Spacer()
        Button(NSLocalizedString("Esporta…", comment: "")) {
          m.export(job, options)
          self.job = nil
        }.disabled(m.busy || (job == .mask && options.masks.isEmpty))
      }
    }.card()
  }
}
struct MaskView: View {
  let image: NSImage
  @Binding var boxes: [CGRect]
  @State private var pending: CGRect?
  var body: some View {
    Text(
      NSLocalizedString("Trascina per coprire le aree da oscurare nella copia PNG.", comment: "")
    ).fixedSize(
      horizontal: false, vertical: true)
    Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
      .overlay {
        GeometryReader { geo in
          let w = geo.size.width
          let h = geo.size.height
          ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(Array((boxes + [pending].compactMap { $0 }).enumerated()), id: \.offset) {
              _, r in
              Color.black.frame(width: r.width * w, height: r.height * h).offset(
                x: r.minX * w, y: r.minY * h)
            }
          }.contentShape(Rectangle()).gesture(
            DragGesture(minimumDistance: 1).onChanged { d in
              let r = CGRect(
                x: d.startLocation.x / w, y: d.startLocation.y / h, width: d.translation.width / w,
                height: d.translation.height / h
              ).standardized
              pending = r.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
            }.onEnded { _ in
              if let pending, !pending.isEmpty { boxes.append(pending) }
              pending = nil
            })
        }
      }
      .frame(maxHeight: 290)
    Button(NSLocalizedString("Annulla ultimo rettangolo", comment: "")) { boxes.removeLast() }
      .disabled(boxes.isEmpty)
  }
}

struct Compression: View {
  let job: Job
  let urls: [URL]
  @Binding var options: Options
  @State private var sizes: (original: Int64, output: Int64)?
  @State private var failed = false
  var photo: Bool { job == .shrink }
  var level: Double { photo ? options.quality : options.videoLevel }
  func bytes(_ n: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
  }
  var body: some View {
    VStack(spacing: 10) {
      HStack {
        Text(
          photo
            ? NSLocalizedString("Qualità JPEG", comment: "")
            : NSLocalizedString("Qualità MP4", comment: ""))
        Spacer()
        Text(
          photo
            ? "\(Int((level*100).rounded()))%"
            : [
              NSLocalizedString("Bassa", comment: ""), NSLocalizedString("Media", comment: ""),
              NSLocalizedString("Alta", comment: ""),
            ][Int(level.rounded())]
        ).bold().foregroundStyle(brand)
      }
      if photo {
        Slider(value: $options.quality, in: 0.05...1, step: 0.01).accessibilityLabel(
          NSLocalizedString("Qualità JPEG", comment: ""))
      } else {
        Slider(value: $options.videoLevel, in: 0...2, step: 1).accessibilityLabel(
          NSLocalizedString("Qualità MP4", comment: ""))
      }
      HStack {
        Text(NSLocalizedString("File più piccolo", comment: ""))
        Spacer()
        Text(NSLocalizedString("Qualità più alta", comment: ""))
      }.font(.caption).foregroundStyle(.secondary)
      Divider()
      HStack {
        Text(
          urls.count > 1
            ? String(format: NSLocalizedString("Stima · %@ file", comment: ""), "\(urls.count)")
            : NSLocalizedString("Dimensione stimata", comment: "")
        ).font(.callout)
        Spacer()
        if let sizes {
          Text(bytes(sizes.original)).foregroundStyle(.secondary)
          Image(systemName: "arrow.right").font(.caption)
          Text(bytes(sizes.output)).bold()
        } else {
          Text(
            failed
              ? NSLocalizedString("Non disponibile", comment: "")
              : NSLocalizedString("Calcolo…", comment: "")
          ).foregroundStyle(.secondary)
        }
      }.lineLimit(1).minimumScaleFactor(0.75)
      Group {
        if let sizes, sizes.original > 0 {
          let delta = (1 - Double(sizes.output) / Double(sizes.original)) * 100
          Text(
            delta > 0
              ? String(
                format: NSLocalizedString("Risparmio stimato · %@%%", comment: ""),
                "\(delta.formatted(.number.precision(.fractionLength(0...1))))")
              : NSLocalizedString("La copia potrebbe essere più grande", comment: "")
          ).foregroundStyle(delta > 0 ? brand : Color.orange)
        } else {
          Text(" ").hidden()
        }
      }.font(.caption.weight(.medium)).frame(maxWidth: .infinity, alignment: .leading)
    }.task(id: level) {
      sizes = nil
      failed = false
      let snapshot = options
      do {
        try await Task.sleep(for: .milliseconds(180))
        let result = try await Export.estimate(urls, job, snapshot)
        try Task.checkCancellation()
        sizes = result
      } catch { if !Task.isCancelled { failed = true } }
    }
  }
}
