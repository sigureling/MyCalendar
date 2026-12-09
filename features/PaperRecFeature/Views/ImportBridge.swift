import WebKit

@MainActor
enum ImportBridge {
    static let channel = "paperrec"

    static let script = WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)

    private static let source = """
        (function () {
          var host = location.hostname;
          if (host !== 'arxiv.org' && !host.endsWith('.arxiv.org')) return;
          var post = function (m) { window.webkit.messageHandlers.\(channel).postMessage(m); };
          var clean = function (t) { return (t || '').replace(/^\\s*Title:\\s*/, '').replace(/\\s+/g, ' ').trim(); };
          function button(id, title) {
            var b = document.createElement('button');
            b.className = 'pr-import'; b.dataset.id = id; b.dataset.title = title; b.textContent = '导入';
            return b;
          }
          function decorate() {
            var ids = [];
            document.querySelectorAll('dl#articles > dt').forEach(function (dt) {
              var a = dt.querySelector('a[title="Abstract"]'), dd = dt.nextElementSibling;
              if (!a || !dd || dd.querySelector('.pr-import')) return;
              var t = dd.querySelector('.list-title');
              var id = a.textContent.replace(/^\\s*arXiv:/, '').trim();
              ids.push(id);
              dd.prepend(button(id, t ? clean(t.textContent) : id));
            });
            var h = document.querySelector('h1.title'), m = location.pathname.match(/^\\/abs\\/(.+?)(v\\d+)?$/);
            if (h && m && !document.querySelector('.pr-import.pr-page')) {
              ids.push(m[1]);
              var b = button(m[1], clean(h.textContent)); b.classList.add('pr-page');
              h.insertAdjacentElement('afterend', b);
            }
            post({ ready: true, ids: ids });
          }
          document.addEventListener('DOMContentLoaded', decorate);
          document.addEventListener('click', function (e) {
            var b = e.target.closest && e.target.closest('.pr-import');
            if (!b) return;
            e.preventDefault(); e.stopPropagation();
            post({ id: b.dataset.id, title: b.dataset.title });
          }, true);
          window.__paperrec = { mark: function (ids) {
            var have = new Set(ids);
            document.querySelectorAll('.pr-import').forEach(function (b) {
              var on = have.has(b.dataset.id);
              b.classList.toggle('pr-done', on); b.textContent = on ? '✓ 已在文库' : '导入';
              b.title = on ? '已在文库里' : '导入到文库的分类';
            });
          } };
        })();
        """

    static func mark(_ ids: [String], in view: WKWebView) {
        let list = String(decoding: try! JSONEncoder().encode(ids), as: UTF8.self)
        view.evaluateJavaScript("window.__paperrec && window.__paperrec.mark(\(list))")
    }
}
