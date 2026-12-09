import AppKit
import WebKit

@MainActor
enum WebStyles {
    static let script = WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)

    private struct Site: Encodable {
        let host: String
        let css: String
        let behaviour: String
        let lists: [String]
    }

    private static var source: String {
        let table = String(decoding: try! JSONEncoder().encode(OnlineSite.all.map(entry)), as: UTF8.self)
        return """
        (function () {
          var host = location.hostname, sites = \(table), site = null;
          for (var i = 0; i < sites.length; i++) {
            var s = sites[i], same = host === s.host || host.endsWith('.' + s.host) || s.host.endsWith('.' + host);
            if (same) { site = s; break; }
          }
          if (!site) return;
          var style = document.createElement('style'); style.textContent = site.css;
          (document.head || document.documentElement).appendChild(style);
          if (site.behaviour === 'expand') {
            var lists = site.lists, pending = false, clicked = 0, observer = null;
            var onList = function () { return lists.indexOf(location.pathname.replace(/\\/$/, '')) >= 0; };
            var seeMore = function () {
              return Array.prototype.find.call(document.querySelectorAll('[class*="_pagination"] button'),
                                               function (x) { return /see more/i.test(x.textContent); });
            };
            var stop = function () { if (observer) { observer.disconnect(); observer = null; } pending = false; };
            var more = function () {
              pending = false;
              if (!observer || !onList()) { stop(); return; }
              var b = seeMore();
              if (!b) {
                if (clicked > 0) stop();
                return;
              }
              if (!b.disabled) { clicked++; b.click(); }
            };
            var arm = function () {
              stop();
              if (!onList()) return;
              clicked = 0;
              observer = new MutationObserver(function () { if (!pending) { pending = true; setTimeout(more, 300); } });
              observer.observe(document, { childList: true, subtree: true });
              more();
            };
            arm();
            document.addEventListener('DOMContentLoaded', function () { more(); });
            window.addEventListener('popstate', arm);
            window.addEventListener('pageshow', function (e) { if (e.persisted) arm(); });
            ['pushState', 'replaceState'].forEach(function (name) {
              var native = history[name];
              history[name] = function () {
                var result = native.apply(this, arguments);
                setTimeout(arm, 0);
                return result;
              };
            });
            return;
          }
          if (site.behaviour !== 'arxiv') return;
          document.addEventListener('click', function (e) {
            if (e.target.closest('a')) return;
            var title = e.target.closest('dd .list-title');
            if (title) {
              var dt = title.closest('dd').previousElementSibling,
                  link = dt && (dt.querySelector('a[title="Download PDF"]') || dt.querySelector('a[title="Abstract"]'));
              if (link) location.href = link.href;
              return;
            }
            var authors = e.target.closest('dd .list-authors');
            if (authors) authors.classList.toggle('open');
          });
        })();
        """
    }

    private static func entry(_ site: OnlineSite) -> Site {
        let style = style(for: site.look)
        return Site(host: site.home.host() ?? "", css: style.css, behaviour: style.behaviour, lists: site.sections.map { OnlineSite.path($0.url) })
    }

    private static func style(for look: OnlineSite.Look) -> (css: String, behaviour: String) {
        switch look {
        case .arxiv: (base + arxiv, "arxiv")
        case .anthropicBlog: (base + anthropic, "expand")
        }
    }

    private static let anthropic = """
    header[data-site-nav], footer, #consent-banner { display: none !important; }
    """

    private static var base: String {
        """
        :root { color-scheme: light dark; \(palette(theme: .fallback, appearance: .aqua)) }
        @media (prefers-color-scheme: dark) { :root { \(palette(theme: .fallback, appearance: .darkAqua)) } }
        :root { --serif: ui-serif, "New York", "Songti SC", Georgia, serif; --sans: -apple-system, "PingFang SC", "Helvetica Neue", sans-serif; --mono: ui-monospace, Menlo, monospace; }

        html, body { background: radial-gradient(120% 1200px at 50% -200px, var(--lamp), transparent 70%) no-repeat, var(--canvas) !important; }
        body { font-family: var(--body-font, var(--sans)) !important; color: var(--ink) !important; -webkit-font-smoothing: antialiased; font-size: 14px; line-height: 1.6; }
        a { color: var(--accent); }
        ::selection { background: var(--mark); }
        input, textarea, select { background: var(--card) !important; color: var(--ink) !important; border-color: var(--line) !important; }
        hr { border-color: var(--line) !important; }

        @supports (animation-timeline: scroll()) {
          body::before { content: ""; position: fixed; inset: 0 0 auto 0; height: 2px; z-index: 10; background: var(--accent); transform-origin: 0 50%; animation: pr-progress linear both; animation-timeline: scroll(root); }
          @keyframes pr-progress { from { transform: scaleX(0); } to { transform: scaleX(1); } }
        }
        @media (prefers-reduced-motion: no-preference) { html { scroll-behavior: smooth; } }
        """
    }

    static func paletteCSS(theme: PaperTheme) -> String {
        let appearance: NSAppearance.Name = theme.isDark ? .darkAqua : .aqua
        return ":root { color-scheme: \(theme.isDark ? "dark" : "light"); \(palette(theme: theme, appearance: appearance)) }"
    }

    private static func palette(theme: PaperTheme, appearance name: NSAppearance.Name) -> String {
        var text = ""
        NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
            let dark = name == .darkAqua
            let ink = rgb(theme.inkColor), accent = rgb(theme.accentColor), seal = rgb(theme.sealColor)
            let lineAlpha: CGFloat = theme.borderWidth > 1 ? 0.85 : (dark ? 0.14 : 0.10)
            let colours: [(String, (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat))] = [("canvas", rgb(theme.paperColor)), ("card", rgb(theme.cardColor)), ("ink", ink),
                ("muted", (ink.r, ink.g, ink.b, 0.56)), ("soft", (ink.r, ink.g, ink.b, 0.84)), ("line", (ink.r, ink.g, ink.b, lineAlpha)),
                ("accent", accent), ("wash", (accent.r, accent.g, accent.b, dark ? 0.22 : 0.10)),
                ("ring", (accent.r, accent.g, accent.b, dark ? 0.55 : 0.35)),
                ("seal", seal), ("lamp", (seal.r, seal.g, seal.b, dark ? 0.07 : 0.05)),
                ("mark", dark ? (0.85, 0.70, 0.30, 0.32) : (0.98, 0.84, 0.36, 0.45)),
                ("shadow", dark ? (0, 0, 0, 0.35) : (0.35, 0.25, 0.12, 0.10))]
            let cardRadius = theme.radius == 0 ? 0 : max(Int(theme.cardRadius), 8)
            let btnRadius = theme.radius == 0 ? 0 : max(Int(theme.radius), 4)
            let titleFont = theme.titleDesign == .monospaced ? "var(--mono)" : "var(--serif)"
            let bodyFont = theme.bodyDesign == .rounded ? "ui-rounded, var(--sans)" : "var(--sans)"
            let vars = colours.map { key, c in
                String(format: "--%@: rgba(%d,%d,%d,%.3f);", key, Int(c.r * 255), Int(c.g * 255), Int(c.b * 255), c.a)
            } + [
                "--radius: \(cardRadius)px;",
                "--btn-radius: \(btnRadius)px;",
                String(format: "--border-w: %.2fpx;", theme.borderWidth),
                "--title-font: \(titleFont);",
                "--body-font: \(bodyFont);",
            ]
            text = vars.joined(separator: " ")
        }
        return text
    }

    private static func rgb(_ colour: NSColor) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        let c = colour.usingColorSpace(.sRGB) ?? colour
        return (c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent)
    }

    private static let arxiv = """

    header.ds-site-header, .ds-announcement, .ds-skip-link, footer, .ds-site-footer, .morefewer, .paging,
    #dlpage > h1, #dlpage > p, #cu-identity, #header, .attribution, .search-block { display: none !important; }
    #content, .content, .content-inner, #dlpage { max-width: 780px; margin: 0 auto !important; padding: 0 28px !important; background: transparent !important; border: none !important; }

    #dlpage > h3, #dlpage > ul, #dlpage > dl#articles ~ dl#articles, dl#articles > h3 { display: none !important; }
    dl#articles { margin: 0 0 40px; padding-top: 10px; }

    dl#articles > dt, #latexml-download-link, .full-text li:has(#latexml-download-link) { display: none !important; }
    dl#articles > dd { position: relative; margin: 18px 0 0 !important; padding: 22px 28px 24px; background: var(--card); border: var(--border-w, 1px) solid var(--line); border-radius: var(--radius, 16px); box-shadow: 0 1px 2px var(--shadow); transition: transform .25s cubic-bezier(.2,.7,.3,1), box-shadow .25s, border-color .25s; }

    dl#articles > dd::before { content: ""; position: absolute; left: -1px; top: 22px; bottom: 22px; width: 3px; border-radius: 0 var(--btn-radius, 3px) var(--btn-radius, 3px) 0; background: var(--accent); transform: scaleY(0); transition: transform .3s cubic-bezier(.2,.7,.3,1); }
    dl#articles > dd:hover { transform: translateY(-2px); border-color: var(--ring); box-shadow: 0 10px 28px var(--shadow); }
    dl#articles > dd:hover::before { transform: scaleY(1); }

    .descriptor, .list-comments, .list-journal-ref, .list-subjects { display: none !important; }

    dd .list-title { font-family: var(--title-font, var(--serif)); font-size: 19px !important; font-weight: 600; line-height: 1.38; letter-spacing: -.005em; margin: 0 !important; padding-right: 104px; color: var(--ink); cursor: pointer; text-decoration: underline 1px transparent; text-underline-offset: 5px; transition: color .2s, text-decoration-color .3s; }
    dd .list-title:hover { color: var(--accent); text-decoration-color: var(--ring); }
    dd .list-authors { font-size: 12.5px; color: var(--muted); letter-spacing: .01em; margin-top: 10px; cursor: pointer; display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; }
    dd .list-authors.open { display: block; cursor: auto; }
    dd .list-authors a { color: var(--muted); text-decoration: none; transition: color .15s; }
    dd .list-authors a:hover { color: var(--accent); }

    dd p.mathjax { font-family: var(--serif); font-size: 15px; line-height: 1.8; color: var(--soft); margin: 14px 0 0; text-align: justify; hyphens: auto; }
    dd p.mathjax::first-letter { float: left; font-size: 3.1em; line-height: .86; font-weight: 600; color: var(--accent); padding: 6px 8px 0 0; }

    .pr-import { font: 600 12.5px var(--title-font, var(--serif)); letter-spacing: .12em; color: var(--card); background: var(--accent); border: 1.5px solid var(--accent); border-radius: var(--btn-radius, 6px); padding: 5px 14px 5px 16px; cursor: pointer; box-shadow: 0 2px 6px var(--shadow); transition: transform .18s cubic-bezier(.2,.7,.3,1), filter .15s, box-shadow .18s; }
    .pr-import:hover { transform: rotate(-3deg) scale(1.05); filter: brightness(1.06); }
    .pr-import:active { transform: rotate(-3deg) scale(.95); box-shadow: none; }
    .pr-import.pr-done { background: transparent; color: var(--accent); box-shadow: none; letter-spacing: .04em; }
    dl#articles > dd > .pr-import { position: absolute; top: 22px; right: 24px; }
    .pr-import.pr-page { margin: 6px 0 14px; padding: 7px 20px; font-size: 13px; }

    #abs-outer { max-width: 1040px; margin: 28px auto !important; padding: 0 28px; }
    #abs-outer .leftcolumn h1.title { font-family: var(--title-font, var(--serif)); font-size: 28px !important; font-weight: 700; line-height: 1.3; margin: 8px 0 !important; }
    #abs-outer .authors { font-size: 14px; color: var(--muted); }
    .extra-services, .extra-services *, .metatable, .dateline, .abs-button { background: transparent !important; color: var(--muted) !important; }
    .extra-services a { color: var(--accent) !important; }
    blockquote.abstract { font-family: var(--serif); font-size: 16px !important; line-height: 1.85; color: var(--soft); background: var(--card); padding: 22px 28px !important; border: var(--border-w, 1px) solid var(--line); border-radius: var(--radius, 16px); margin: 18px 0 !important; text-align: justify; }
    """
}
