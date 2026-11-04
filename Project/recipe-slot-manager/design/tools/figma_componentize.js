// Figma 화면 시안을 컴포넌트로 바꾸는 코드. Figma MCP 의 use_figma 에 붙여 넣어 쓴다(Node 로 돌리지 않는다).
//
// 화면 프레임에서 같은 구조(자식 종류 순서)와 높이를 가진 묶음을 찾아, 모양(칠·선·글꼴)이 같은 것끼리
// 변형 하나로 묶은 컴포넌트를 디자인 시스템 페이지의 "화면 부품" 섹션에 만들고, 원래 묶음을 인스턴스로 바꾼다.
// - 묶음 안 글자 중 서로 다른 것은 글자 속성으로 만들고 인스턴스에 원래 글자를 넣는다.
// - 눌렀을 때 이동(프로토타입)과, 사진·점처럼 칸마다 다른 칠은 인스턴스로 옮긴다.
// - 격자(GRID) 부모 안의 칸은 원래 칸 자리에 다시 놓는다.
//
// 쓰는 법: 이 파일 내용 뒤에 아래처럼 만들 부품을 적고 `return` 한다. 큰 묶음(카드)부터 작은 묶음(알약) 순서로.
//   const specs = [
//     { name: 'Slot Row', ex: ['23:30', '25:36'], props: ['Slot', 'Recipe', 'Film', 'Badge'],
//       desc: '카메라 슬롯 한 줄 …', variant: t => t[1] === '비움' ? 'State=Empty' : 'State=Default' },
//   ];
//   const out = []; for (const s of specs) out.push(await build(s)); return out;
// ex: 본보기 노드 id(여러 개면 구조가 다른 변형까지), strict: 본보기와 모양이 같은 것만, bindAll: 하나뿐이어도 글자 속성으로,
// variant(글자 배열, 묶음) → 'Prop=Value' 이름(undefined 면 그 모양은 건너뜀).
// use_figma 공통: 화면 프레임의 반복 묶음을 '화면 부품' 섹션의 컴포넌트로 만들고 인스턴스로 바꾼다.
const DS = await figma.getNodeByIdAsync('45:2');
const page = figma.root.children.find(p => p.name === '화면 시안');
const vars = await figma.variables.getLocalVariablesAsync('COLOR');
const vname = id => (vars.find(v => v.id === id) || {}).name || id;
const inInstance = n => { let p = n.parent; while (p && p.type !== 'PAGE') { if (p.type === 'INSTANCE') return true; p = p.parent; } return false; };
const under = (x, root) => { let p = x.parent; while (p && p !== root) { if (p.type === 'INSTANCE') return true; p = p.parent; } return false; };
const ownTexts = n => n.findAll(x => x.type === 'TEXT' && !under(x, n));
const sig = n => n.type === 'TEXT' ? 'T' : n.type === 'INSTANCE' ? `I(${n.mainComponent?.parent?.type === 'COMPONENT_SET' ? n.mainComponent.parent.name : n.mainComponent?.name})` : `${n.type[0]}${'children' in n ? '[' + n.children.map(sig).join(',') + ']' : ''}`;
const col = p => p.type === 'SOLID' ? (p.boundVariables?.color ? 'v:' + vname(p.boundVariables.color.id) : 'h:' + [p.color.r, p.color.g, p.color.b].map(x => Math.round(x * 255)).join(',')) + ':' + (p.opacity ?? 1).toFixed(2) : p.type;
const paints = ps => Array.isArray(ps) ? ps.filter(p => p.visible !== false).map(col).join('+') : 'mixed';
const free = n => (n.type === 'FRAME' && n.children.length === 0) || (Array.isArray(n.fills) && n.fills.some(p => p.type === 'IMAGE'));
function skey(n) { let s = n.type[0] + ':' + (free(n) ? '*' : paints(n.fills)) + '/' + paints(n.strokes); if (n.type === 'TEXT') s += ':' + String(n.fontSize) + ':' + (n.fontName.family || '') + (n.fontName.style || ''); if (n.type === 'VECTOR') s += ':' + (n.vectorPaths?.[0]?.data || '').length; if (n.type === 'INSTANCE') s += ':' + n.mainComponent?.name; if ('children' in n && n.type !== 'INSTANCE') s += '[' + n.children.map(skey).join(',') + ']'; return s; }
const dfs = n => [n, ...('findAll' in n ? n.findAll(() => true) : [])];
let sec = DS.children.find(n => n.type === 'SECTION' && n.name === '화면 부품');
if (!sec) {
  const bottom = DS.children.reduce((m, c) => Math.max(m, c.y + c.height), 0);
  const left = DS.children.reduce((m, c) => Math.min(m, c.x), Infinity);
  sec = figma.createSection(); sec.name = '화면 부품'; DS.appendChild(sec); sec.x = left; sec.y = bottom + 200; sec.resizeWithoutConstraints(2600, 400);
  const bg = vars.find(v => v.name === 'color/background');
  if (bg) sec.fills = [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: { r: 0.07, g: 0.07, b: 0.07 } }, 'color', bg)];
  sec.setSharedPluginData('rsm', 'cur', JSON.stringify({ x: 80, y: 80, h: 0 }));
}
function place(node) {
  const c = JSON.parse(sec.getSharedPluginData('rsm', 'cur'));
  if (c.x > 80 && c.x + node.width > 2520) { c.x = 80; c.y += c.h + 80; c.h = 0; }
  node.x = c.x; node.y = c.y; c.x += node.width + 80; c.h = Math.max(c.h, node.height);
  sec.setSharedPluginData('rsm', 'cur', JSON.stringify(c));
  sec.resizeWithoutConstraints(Math.max(sec.width, 2600), Math.max(sec.height, c.y + c.h + 80));
}
async function swapIn(m, inst) {
  const a = dfs(m), b = dfs(inst);
  // 눌렀을 때 이동(프로토타입)과 사진·점처럼 칸마다 다른 칠을 먼저 옮긴다.
  let lost = 0;
  for (let i = 0; i < a.length && i < b.length; i++) {
    if (a[i].reactions && a[i].reactions.length) { try { await b[i].setReactionsAsync(a[i].reactions); } catch (e) { lost++; } }
    if (i > 0 && free(a[i]) && JSON.stringify(a[i].fills) !== JSON.stringify(b[i].fills)) { try { b[i].fills = a[i].fills; } catch (e) { lost++; } }
  }
  const p = m.parent, idx = p.children.indexOf(m);
  const grid = p.layoutMode === 'GRID' ? [m.gridRowAnchorIndex, m.gridColumnAnchorIndex] : null;
  const auto = 'layoutMode' in p && p.layoutMode !== 'NONE' && !grid && m.layoutPositioning !== 'ABSOLUTE';
  const { x, y, width, height, layoutAlign, layoutGrow, layoutPositioning } = m;
  p.insertChild(idx, inst);
  inst.resize(Math.max(1, width), Math.max(1, height));
  if (grid) { m.remove(); inst.setGridChildPosition(grid[0], grid[1]); return lost; }
  if (auto) { inst.layoutAlign = layoutAlign === 'STRETCH' ? 'STRETCH' : 'INHERIT'; inst.layoutGrow = layoutGrow > 0 ? 1 : 0; }
  else { if (layoutPositioning === 'ABSOLUTE') inst.layoutPositioning = 'ABSOLUTE'; inst.x = x; inst.y = y; }
  m.remove();
  return lost;
}
async function build(spec) {
  const exs = []; for (const id of [].concat(spec.ex)) { const e = await figma.getNodeByIdAsync(id); if (e && !inInstance(e)) exs.push(e); }
  if (!exs.length) return { name: spec.name, skipped: 'exemplar gone' };
  const sigs = new Set(exs.map(sig)), keys = new Set(exs.map(skey));
  const ms = [];
  for (const s of page.children.filter(n => n.type === 'FRAME')) for (const n of s.findAllWithCriteria({ types: ['FRAME'] })) {
    if (inInstance(n) || !sigs.has(sig(n)) || !exs.some(e => Math.abs(n.height - e.height) <= 3)) continue;
    if (spec.strict && !keys.has(skey(n))) continue;
    ms.push(n);
  }
  const ids = new Set(ms.map(n => n.id));
  const top = ms.filter(n => { let p = n.parent; while (p && p.type !== 'PAGE') { if (ids.has(p.id)) return false; p = p.parent; } return true; });
  const groups = new Map(); for (const n of top) { const k = skey(n); if (!groups.has(k)) groups.set(k, []); groups.get(k).push(n); }
  const fonts = new Map(); for (const n of top) for (const t of n.findAll(x => x.type === 'TEXT')) for (const f of t.getRangeAllFontNames(0, t.characters.length)) fonts.set(f.family + '|' + f.style, f);
  await Promise.all([...fonts.values()].map(f => figma.loadFontAsync(f)));
  const comps = []; const used = new Set();
  let gi = 0;
  for (const [, mem] of groups) {
    gi++;
    let vn = spec.variant ? spec.variant(ownTexts(mem[0]).map(t => t.characters), mem) : (groups.size > 1 ? `Style=${gi}` : null);
    if (vn === undefined) continue;
    if (vn && used.has(vn)) vn = vn + ' ' + gi; used.add(vn);
    const c = mem[0].clone(); sec.appendChild(c);
    const comp = figma.createComponentFromNode(c); comp.name = vn || spec.name;
    const i = mem.find(x => x.height > 4); if (comp.height < 4 && i) comp.resize(i.width, i.height);
    comps.push({ comp, mem });
  }
  if (!comps.length) return { name: spec.name, made: 0 };
  let main;
  if (comps.length > 1) {
    main = figma.combineAsVariants(comps.map(c => c.comp), sec);
    main.layoutMode = 'VERTICAL'; main.itemSpacing = 16; main.paddingLeft = main.paddingRight = main.paddingTop = main.paddingBottom = 16;
    main.primaryAxisSizingMode = 'AUTO'; main.counterAxisSizingMode = 'AUTO'; main.fills = []; main.cornerRadius = 8;
    main.strokes = [{ type: 'SOLID', color: { r: 0.59, g: 0.28, b: 1 } }]; main.dashPattern = [6, 4];
    for (const { comp } of comps) { comp.layoutPositioning = 'AUTO'; comp.layoutAlign = 'INHERIT'; comp.layoutGrow = 0; }
  } else main = comps[0].comp;
  main.name = spec.name; main.description = spec.desc;
  const names = spec.props || [], key = {};
  for (const { comp, mem } of comps) {
    const tc = ownTexts(comp), tm = mem.map(m => ownTexts(m).map(t => t.characters));
    tc.forEach((t, i) => {
      if (i >= names.length || !names[i]) return;
      if (!spec.bindAll && new Set(tm.map(a => a[i])).size < 2) return;
      if (!key[names[i]]) key[names[i]] = main.addComponentProperty(names[i], 'TEXT', t.characters);
      t.componentPropertyReferences = { characters: key[names[i]] };
    });
  }
  place(main);
  let made = 0, lost = 0;
  for (const { comp, mem } of comps) {
    const tc = ownTexts(comp);
    for (const m of mem) {
      const inst = comp.createInstance(); const tm = ownTexts(m); const props = {};
      tc.forEach((t, i) => { const r = t.componentPropertyReferences?.characters; if (r && tm[i]) props[r] = tm[i].characters; });
      if (Object.keys(props).length) inst.setProperties(props);
      const ti = ownTexts(inst);
      ti.forEach((t, i) => { if (tm[i] && !tc[i].componentPropertyReferences?.characters && t.characters !== tm[i].characters) t.characters = tm[i].characters; });
      lost += await swapIn(m, inst); made++;
    }
  }
  return { name: spec.name, id: main.id, variants: comps.map(c => c.comp.name + ':' + c.mem.length).join(', '), props: Object.keys(key).join(','), made, lost };
}
