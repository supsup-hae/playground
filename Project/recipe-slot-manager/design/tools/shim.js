// Local stand-in for the design canvas runtime: enough of x-dc / sc-for / sc-if / {{}} to screenshot mockups.
class DCLogic {
  constructor(props) { this.props = props || {}; this.state = {}; }
  setState(patch) { this.state = { ...this.state, ...patch }; window.__dcRender(); }
}
window.DCLogic = DCLogic;

document.addEventListener('DOMContentLoaded', () => {
  const host = document.querySelector('x-dc');
  const helmet = host.querySelector('helmet');
  if (helmet) { for (const n of [...helmet.childNodes]) document.head.appendChild(n); helmet.remove(); }
  const tpl = document.createElement('template');
  tpl.innerHTML = host.innerHTML;
  host.innerHTML = '';
  const src = document.querySelector('script[type="text/x-dc"]').textContent;
  const Component = new Function('DCLogic', src + '\nreturn Component;')(DCLogic);
  const comp = new Component({});

  // Like the real runtime: a hole is a dotted lookup or a literal, never an expression.
  const dotted = /^\s*(\$?[A-Za-z_][\w$]*(\.[\w$]+)*|true|false|null|-?\d+(\.\d+)?|'[^']*')\s*$/;
  const evalExpr = (expr, ctx) => {
    if (!dotted.test(expr)) { console.error('not a dotted lookup: ' + expr); return undefined; }
    const keys = Object.keys(ctx);
    try { return new Function(...keys, 'return (' + expr + ');')(...keys.map((k) => ctx[k])); }
    catch (e) { console.error('expr failed: ' + expr + ' -> ' + e.message); return undefined; }
  };
  const whole = /^\s*\{\{([^}]+)\}\}\s*$/;
  const interp = (s, ctx) => s.replace(/\{\{([^}]+)\}\}/g, (_, e) => { const v = evalExpr(e, ctx); return v == null ? '' : String(v); });

  const walk = (node, ctx, out) => {
    if (node.nodeType === 3) { out.push(document.createTextNode(interp(node.textContent, ctx))); return; }
    if (node.nodeType !== 1) return;
    const tag = node.localName;
    if (tag === 'sc-for') {
      const list = evalExpr(node.getAttribute('list').match(whole)[1], ctx) || [];
      const as = node.getAttribute('as');
      list.forEach((item, i) => { for (const c of node.childNodes) walk(c, { ...ctx, [as]: item, $index: i }, out); });
      return;
    }
    if (tag === 'sc-if') {
      if (evalExpr(node.getAttribute('value').match(whole)[1], ctx)) for (const c of node.childNodes) walk(c, ctx, out);
      return;
    }
    const el = document.createElementNS(node.namespaceURI, tag);
    for (const a of node.attributes) {
      if (a.name.startsWith('hint-')) continue;
      const m = a.value.match(whole);
      if (/^on[a-z]/i.test(a.name) && m) {
        const fn = evalExpr(m[1], ctx);
        if (typeof fn === 'function') el.addEventListener(a.name.slice(2).toLowerCase(), fn);
        continue;
      }
      if (m) {
        const v = evalExpr(m[1], ctx);
        if (a.name === 'disabled' && !v) continue;
        el.setAttribute(a.name, v == null ? '' : String(v));
      } else el.setAttribute(a.name, interp(a.value, ctx));
    }
    const kids = [];
    for (const c of (node.content || node).childNodes) walk(c, ctx, kids);
    kids.forEach((k) => el.appendChild(k));
    out.push(el);
  };

  window.__dcRender = () => {
    const vals = comp.renderVals();
    const out = [];
    for (const c of tpl.content.childNodes) walk(c, vals, out);
    host.replaceChildren(...out);
  };
  window.__dc = comp;
  window.__dcRender();
});
