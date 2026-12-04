#!/usr/bin/env python3
"""Boards for the decisions still open on 2026-12-04 (docs/decisions.md).

Writes four boards into <out>/project/ (the published canvas's work folder):

- PendMotion   B2  photo list -> detail, set compare rows appearing in turn
- PendLabels   C3  English stamp titles on plates, or Korean
- PendParts    C4  the recipe picker drawn two ways today, one shared part
- PendSpacing  E1  AppSpacing.xxl = 32, used once (log panel)

With --index, also adds the page "pending", the four boards and the title
note to <out>/project/canvas.json, keeping every other key.

    python3 tools/pending_choices.py <canvas work folder> [--index]
"""

import json
import sys
from pathlib import Path

FONT = (
    '<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:'
    'wght@500;600;700&amp;display=swap" rel="stylesheet">'
)

# Same palette and type as WideRefine (lib/design/tokens.dart).
BASE_CSS = """
*{box-sizing:border-box}
body{margin:0;background:#0B0A09;color:#EDEDEB;font-family:-apple-system,'Noto Sans KR',sans-serif}
.page{padding:48px 56px 72px;width:1920px}
.eyebrow{font:700 12px 'Barlow Condensed',sans-serif;letter-spacing:.18em;color:#8A8781}
h1{margin:6px 0 10px;font-size:30px;font-weight:700}
h2{margin:0 0 6px;font-size:22px;font-weight:700}
h2 small{font:700 14px 'Barlow Condensed',sans-serif;letter-spacing:.12em;color:#E85A47;margin-right:10px}
.lede{max-width:980px;font-size:15px;line-height:24px;color:#9C9A96;margin:0 0 36px}
.lede b,.say b,.pts b{color:#EDEDEB;font-weight:600}
.sec{margin:0 0 56px;padding-top:32px;border-top:1px solid #262523}
.say{max-width:980px;font-size:15px;line-height:24px;color:#9C9A96;margin:0 0 20px}
.row{display:flex;gap:40px;align-items:flex-start;flex-wrap:wrap}
.fig{display:flex;flex-direction:column;gap:12px}
.tag{display:flex;align-items:center;gap:8px;font-size:16px;font-weight:600}
.tag i{font:700 12px 'Barlow Condensed',sans-serif;font-style:normal;letter-spacing:.12em;padding:3px 8px;border-radius:4px;background:#201F1D;color:#9C9A96}
.tag i.rec{background:#3B1E1A;color:#E85A47}
.pts{margin:0;padding-left:18px;max-width:560px;font-size:14px;line-height:22px;color:#9C9A96}
.plate{border:1px solid #2F2D2B;border-radius:12px;overflow:hidden;background:#1A1917}
.plate>h4{margin:0;height:32px;display:flex;align-items:center;padding:0 12px;background:#E6E3DD;color:#131210;font:700 13px 'Barlow Condensed','Noto Sans KR',sans-serif;letter-spacing:.14em}
.plate>h4.ko{font:700 13px -apple-system,'Noto Sans KR',sans-serif;letter-spacing:.02em}
.plate>h4 em{margin-left:auto;font-style:normal;font-weight:600;letter-spacing:.04em}
.kv{height:36px;display:flex;align-items:center;padding:0 12px;border-top:1px solid #262523;font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.14em;color:#9C9A96}
.kv:first-of-type{border-top:0}
.kv b{margin-left:auto;font:700 17px 'Barlow Condensed',sans-serif;letter-spacing:.02em;color:#EDEDEB}
.chips{display:flex;gap:8px;flex-wrap:wrap}
.chip{height:40px;padding:0 16px;border-radius:8px;border:1px solid #2F2D2B;background:#1A1917;color:#9C9A96;font:600 14px -apple-system,'Noto Sans KR',sans-serif;cursor:pointer}
.chip.on{background:#3B1E1A;border-color:#E85A47;color:#EDEDEB}
.chip:hover{filter:brightness(1.15)}
"""


def board(title, css, body, script, w, h):
    return f"""<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
{FONT}
<style>
{BASE_CSS}
{css}
</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
{script}
</script>
</body>
</html>
"""


STATIC = "class Component extends DCLogic {\n  renderVals() { return {}; }\n}"

# ---------------------------------------------------------------- B2 motion

# Phone stage 360 x 640. Thumbnail grid: 16 side, 3 columns of 104, gap 6,
# below a 56 head. The pressed photo is row 1, column 2.
THUMB = (126, 72, 104, 104)
HERO = (0, 56, 360, 240)
PHOTOS = [
    "#5B6670,#6B5A66", "#7A6A55,#56606B", "#3E4E5C,#806C58",
    "#8C7B6A,#44505E", "#4C5A4A,#6E7A70", "#6B5A66,#5A4E48",
    "#56606B,#73808A", "#806C58,#5B6670", "#44505E,#8C7B6A",
    "#6E7A70,#4C5A4A", "#5A4E48,#7A6A55", "#73808A,#3E4E5C",
]
PICKED = 1


def rect(r):
    x, y, w, h = r
    return f"left:{x}px;top:{y}px;width:{w}px;height:{h}px"


def motion_keyframes():
    out = []
    for p in (0, 1):
        out.append(
            f"@keyframes hin{p}{{from{{{rect(THUMB)};border-radius:8px}}to{{{rect(HERO)};border-radius:0}}}}"
            f"@keyframes hout{p}{{from{{{rect(HERO)};border-radius:0}}to{{{rect(THUMB)};border-radius:8px}}}}"
            f"@keyframes fin{p}{{from{{opacity:0}}to{{opacity:1}}}}"
            f"@keyframes fout{p}{{from{{opacity:1}}to{{opacity:0}}}}"
            f"@keyframes rest{p}{{from{{opacity:1}}to{{opacity:1}}}}"
            # Today's page: a rounded window grows out of the pressed cell.
            f"@keyframes clipin{p}{{from{{clip-path:inset(72px 130px 464px 126px round 16px);opacity:0}}"
            f"50%{{opacity:1}}to{{clip-path:inset(0 0 0 0 round 0);opacity:1}}}}"
            f"@keyframes clipout{p}{{from{{clip-path:inset(0 0 0 0 round 0);opacity:1}}"
            f"to{{clip-path:inset(72px 130px 464px 126px round 16px);opacity:0}}}}"
            f"@keyframes pass{p}{{from{{transform:scale(1);opacity:1}}70%{{opacity:0}}to{{transform:scale(1.04);opacity:0}}}}"
            f"@keyframes back{p}{{from{{transform:scale(1.04);opacity:0}}30%{{opacity:0}}to{{transform:scale(1);opacity:1}}}}"
            f"@keyframes wave{p}{{from{{transform:translateY(8px);opacity:0}}to{{transform:none;opacity:1}}}}"
        )
    return "".join(out)


def motion_rules():
    e = "cubic-bezier(.22,1,.36,1)"
    r = []
    for p in (0, 1):
        s = f".p{p}"
        r += [
            # A: today, the page grows out of the cell (OpenFrom).
            f"{s}.A.open .det{{animation:clipin{p} calc(440ms*var(--k)) {e} both}}",
            f"{s}.A.open .lst{{animation:pass{p} calc(440ms*var(--k)) {e} both}}",
            f"{s}.A.back .det{{animation:clipout{p} calc(300ms*var(--k)) {e} both}}",
            f"{s}.A.back .lst{{animation:back{p} calc(300ms*var(--k)) {e} both}}",
            # B: the photo itself carries over; the rest fades in after it.
            f"{s}.B.open .hero{{animation:hin{p} calc(440ms*var(--k)) {e} both}}",
            f"{s}.B.open .dbg{{animation:fin{p} calc(200ms*var(--k)) linear both}}",
            f"{s}.B.open .dtxt{{animation:fin{p} calc(200ms*var(--k)) linear calc(240ms*var(--k)) both}}",
            f"{s}.B.back .hero{{animation:hout{p} calc(300ms*var(--k)) {e} both}}",
            f"{s}.B.back .dbg{{animation:fout{p} calc(200ms*var(--k)) linear calc(100ms*var(--k)) both}}",
            f"{s}.B.back .dtxt{{animation:fout{p} calc(120ms*var(--k)) linear both}}",
        ]
        for i, ms in enumerate([0, 30, 55, 75, 90, 100, 105]):
            r.append(
                f"{s}.W .crow:nth-child({i + 1}){{animation:wave{p} calc(300ms*var(--k)) {e} calc({ms}ms*var(--k)) both}}"
            )
    return "\n".join(r)


MOTION_CSS = """
.stage{position:relative;width:360px;height:640px;border:1px solid #2F2D2B;border-radius:24px;overflow:hidden;background:#131210}
.lst{position:absolute;inset:0;transform-origin:50% 22%}
.hd{height:56px;display:flex;align-items:center;padding:0 16px;font-size:20px;font-weight:700;border-bottom:1px solid #262523}
.grid{position:absolute;left:16px;top:72px;display:grid;grid-template-columns:repeat(3,104px);gap:6px}
.grid i{height:104px;border-radius:8px;display:block}
.grid button{all:unset;cursor:pointer;height:104px;border-radius:8px;outline:2px solid transparent}
.grid button:focus-visible{outline-color:#9C9A96}
.det,.dbg{position:absolute;inset:0;background:#131210}
.det .ph{position:absolute;left:0;top:56px;width:360px;height:240px}
.dtxt{position:absolute;left:0;right:0;top:0}
.dtxt .hd{gap:12px}
.dtxt .bt{width:40px;height:40px;border:1px solid #2F2D2B;border-radius:8px;display:grid;place-items:center;color:#9C9A96}
.vline{position:absolute;left:16px;right:16px;top:312px;display:flex;flex-direction:column;gap:6px}
.vline b{font-size:17px}
.vline span{font:600 14px 'Barlow Condensed',sans-serif;letter-spacing:.06em;color:#9C9A96}
.hero{position:absolute;display:block}
.stage .hide{display:none}
.ctl{display:flex;gap:8px;align-items:center}
.cmp{width:360px;border:1px solid #2F2D2B;border-radius:12px;overflow:hidden;background:#1A1917}
.cmp>h4{margin:0;height:32px;display:flex;align-items:center;padding:0 12px;background:#E6E3DD;color:#131210;font:700 13px 'Barlow Condensed',sans-serif;letter-spacing:.14em}
.crow{height:48px;display:flex;align-items:center;gap:12px;padding:0 12px;border-top:1px solid #262523;font-size:14px}
.crow:first-child{border-top:0}
.crow .n{font:600 13px 'Barlow Condensed',sans-serif;color:#8A8781;width:22px}
.crow.ch{background:#E6E3DD;color:#131210}
.crow.ch .n{color:#5C5954}
.crow small{margin-left:auto;color:#9C9A96;font-size:12px}
.crow.ch small{color:#5C5954}
"""


def photo_grid(clickable):
    cells = []
    for i, g in enumerate(PHOTOS):
        bg = f"background:linear-gradient(160deg,{g})"
        if clickable and i == PICKED:
            cells.append(
                f'<button type="button" aria-label="사진 열기" onClick="{{{{{clickable}}}}}" style="{bg}"></button>'
            )
        else:
            cells.append(f'<i style="{bg}"></i>')
    return '<div class="grid">' + "".join(cells) + "</div>"


def stage(key):
    hero_bg = f"background:linear-gradient(160deg,{PHOTOS[PICKED]})"
    back_svg = (
        '<svg width="20" height="20" viewBox="0 0 256 256" aria-hidden="true" fill="none" '
        'stroke="currentColor" stroke-width="16" stroke-linecap="round" stroke-linejoin="round">'
        '<path d="M160 208 80 128l80-80"/></svg>'
    )
    detail_text = (
        '<div class="dtxt"><div class="hd"><button type="button" class="bt" aria-label="뒤로" '
        f'onClick="{{{{{key}.close}}}}" style="all:unset;cursor:pointer;width:40px;height:40px;border:1px solid #2F2D2B;'
        f'border-radius:8px;display:grid;place-items:center;color:#9C9A96">{back_svg}</button>사진</div>'
        '<div class="vline"><b>Kodachrome 64</b><span>CLASSIC CHROME · DR400 · H −1 S +1 · 5200K</span>'
        '<span>12월 2일 19:40 · 서울</span></div></div>'
    )
    if key == "a":
        det = (
            f'<div class="det {{{{a.detCls}}}}"><div class="ph" style="{hero_bg}"></div>{detail_text}</div>'
        )
        return (
            f'<div class="stage {{{{a.cls}}}}" style="--k:{{{{k}}}}">'
            f'<div class="lst"><div class="hd">사진</div>{photo_grid("a.open")}</div>{det}</div>'
        )
    return (
        f'<div class="stage {{{{b.cls}}}}" style="--k:{{{{k}}}}">'
        f'<div class="lst"><div class="hd">사진</div>{photo_grid("b.open")}</div>'
        f'<div class="dbg {{{{b.detCls}}}}"></div>'
        f'<div class="{{{{b.detCls}}}}">{detail_text}</div>'
        f'<i class="hero {{{{b.detCls}}}}" style="{hero_bg};{rect(HERO)}"></i></div>'
    )


def compare_plate():
    rows = [
        ("C1", "Kodachrome 64", "그대로", False),
        ("C2", "Portra 400", "Ektar 100 → Portra 400", True),
        ("C3", "Tri-X", "Cinestill → Tri-X", True),
        ("C4", "Superia", "비워 둠 → Superia", True),
        ("C5", "Classic Neg", "그대로", False),
        ("C6", "Acros", "그대로", False),
        ("C7", "비워 둠", "그대로", False),
    ]
    out = []
    for n, name, note, ch in rows:
        out.append(
            f'<div class="crow{" ch" if ch else ""}"><span class="n">{n}</span>{name}<small>{note}</small></div>'
        )
    return '<div class="cmp"><h4>C1–C7</h4><div class="{{w.cls}}" style="--k:{{k}}">' + "".join(out) + "</div></div>"


def pend_motion():
    css = MOTION_CSS + motion_keyframes() + "\n" + motion_rules()
    body = f"""<div class="page">
  <div class="eyebrow">정할 것 B2 · 2026-12-04</div>
  <h1>이어지는 전환</h1>
  <p class="lede">사진을 누르면 상세로, 세트를 비교하면 C1–C7 줄이 나타나는 움직임입니다. <b>사진을 누르거나 재생</b>을 눌러 보세요. 4배 느리게도 볼 수 있습니다.</p>
  <div class="ctl" style="margin:0 0 32px"><sc-for list="{{{{speeds}}}}" as="s" hint-placeholder-count="2"><button type="button" class="chip {{{{s.cls}}}}" onClick="{{{{s.pick}}}}">{{{{s.t}}}}</button></sc-for></div>
  <section class="sec">
    <h2><small>B2-1</small>사진 목록 → 사진 상세</h2>
    <p class="say">지금 앱은 누른 칸 자리에서 둥근 창이 커지며 상세 화면이 드러납니다(<b>OpenFrom</b>, 440ms). 바꾸는 안은 <b>누른 사진 자체가</b> 상세의 큰 사진 자리로 옮겨 가고, 머리와 값 한 줄은 그 뒤에 나타납니다. 뒤로 가면 사진이 원래 칸으로 돌아갑니다(300ms).</p>
    <div class="row">
      <div class="fig"><div class="tag"><i>A</i>지금 그대로 · 칸에서 화면이 열림</div>{stage("a")}
        <div class="ctl"><button type="button" class="chip" onClick="{{{{a.play}}}}">재생</button></div>
        <ul class="pts"><li>상세 화면 전체가 칸 모양 창 안에 보이며 커집니다. 창이 작을 때는 상세의 왼쪽 위(뒤로 단추·제목)가 보입니다.</li><li>세트·레시피 목록도 같은 열림을 씁니다.</li></ul></div>
      <div class="fig"><div class="tag"><i class="rec">B · 권장</i>사진이 이어짐</div>{stage("b")}
        <div class="ctl"><button type="button" class="chip" onClick="{{{{b.play}}}}">재생</button></div>
        <ul class="pts"><li>어느 사진을 열었는지 눈으로 따라갈 수 있습니다.</li><li>사진에만 쓰고, 세트·레시피 목록은 지금(A)대로 둡니다.</li><li>움직임 줄이기 설정이면 둘 다 흐려지며 바뀝니다.</li></ul></div>
    </div>
  </section>
  <section class="sec">
    <h2><small>B2-2</small>세트 비교 줄이 차례로 나타남</h2>
    <p class="say">세트 비교 화면(R2-E)은 지금 C1–C7 일곱 줄이 한 번에 보입니다. 바꾸는 안은 앱의 물결(0·30·55·75·90·100·105ms, 8px 떠오르며 300ms)을 처음 열 때 한 번만 씁니다. 읽은 슬롯 카드 일곱 장과 같은 움직임입니다.</p>
    <div class="row">
      <div class="fig"><div class="tag"><i>A</i>지금 그대로 · 한 번에</div>{compare_plate().replace("{{w.cls}}", "{{w.noCls}}")}</div>
      <div class="fig"><div class="tag"><i class="rec">B · 권장</i>차례로 나타남</div>{compare_plate()}
        <div class="ctl"><button type="button" class="chip" onClick="{{{{w.play}}}}">재생</button></div>
        <ul class="pts"><li>새 값 없이 있는 물결을 씁니다.</li><li>"다시 읽기"로 값이 바뀔 때는 물결 없이 글자만 굴러 바뀝니다.</li></ul></div>
    </div>
  </section>
</div>"""
    script = """class Component extends DCLogic {
  renderVals() {
    const st = this.state || {};
    const k = st.k || 1;
    const par = (key) => 'p' + ((st[key + 'T'] || 0) % 2);
    const bump = (key, patch) => this.setState({ ...patch, [key + 'T']: (((this.state || {})[key + 'T']) || 0) + 1 });
    const stageOf = (key, ms) => {
      const ph = st[key] || 'list';
      const close = () => {
        if (!this.state || this.state[key] !== 'open') return;
        bump(key, { [key]: 'back' });
        clearTimeout(this['_' + key]);
        this['_' + key] = setTimeout(() => this.setState({ [key]: 'list' }), ms * ((this.state && this.state.k) || 1) + 60);
      };
      const open = () => { const now = (this.state || {})[key]; if (now && now !== 'list') return; clearTimeout(this['_' + key]); bump(key, { [key]: 'open' }); };
      const play = () => {
        clearTimeout(this['_' + key]);
        bump(key, { [key]: 'open' });
        const kk = (this.state && this.state.k) || 1;
        this['_' + key] = setTimeout(close, (440 + 900) * kk);
      };
      return { cls: [par(key), key.toUpperCase(), ph].join(' '), detCls: ph === 'list' ? 'hide' : '', open, close, play };
    };
    const w = st.w || 0;
    return {
      k,
      a: stageOf('a', 300),
      b: stageOf('b', 300),
      w: { cls: w ? par('w') + ' W' : '', noCls: '', play: () => bump('w', { w: 1 }) },
      speeds: [1, 4].map((v) => ({ t: v === 1 ? '보통 속도' : '4배 느리게', cls: v === k ? 'on' : '', pick: () => this.setState({ k: v }) })),
    };
  }
}"""
    return board("이어지는 전환", css, body, script, 1920, 2060)


# ---------------------------------------------------------------- C3 labels

LABELS = [
    # (English, Korean, kind) kind: value = camera value plate, act = action
    ("FILM", "필름", "value"),
    ("TONE", "톤", "value"),
    ("WHITE BALANCE", "화이트 밸런스", "value"),
    ("WB SHIFT", "WB 시프트", "value"),
    ("PHOTOS", "사진", "app"),
    ("VERSIONS", "버전", "app"),
    ("PLACE", "장소", "app"),
    ("SAVE TO", "저장할 슬롯", "act"),
    ("RESTORE", "백업에서 복원", "act"),
    ("SOURCES", "사진 출처", "act"),
]

LABEL_CSS = """
.opt{display:grid;grid-template-columns:repeat(5,300px);gap:16px}
.plate{width:300px}
.plate .kv b{font-size:15px}
.legend{font-size:13px;color:#8A8781;margin:0 0 8px}
"""


def label_plate(en, ko, use_ko, sample):
    head = f'<h4 class="ko">{ko}</h4>' if use_ko else f"<h4>{en}</h4>"
    return f'<div class="plate">{head}<div class="kv">{sample[0]}<b>{sample[1]}</b></div></div>'


SAMPLES = {
    "FILM": ("SIM", "CLASSIC CHROME"),
    "TONE": ("H / S", "−1 / +1"),
    "WHITE BALANCE": ("WB", "5200K"),
    "WB SHIFT": ("R / B", "+2 / −4"),
    "PHOTOS": ("최근", "14장"),
    "VERSIONS": ("지금", "v3"),
    "PLACE": ("서울", "노량진"),
    "SAVE TO": ("슬롯", "C3"),
    "RESTORE": ("백업", "12월 2일"),
    "SOURCES": ("폴더", "2개"),
}


def pend_labels():
    sections = []
    opts = [
        ("A", "지금 그대로 · 모두 영어", lambda kind: False, False,
         "카메라 메뉴(X-T5 는 영어 메뉴를 쓸 때)와 같은 낱말입니다. 글꼴이 숫자 글꼴(Barlow Condensed)이라 판 머리가 각인처럼 보입니다."),
        ("B", "모두 한국어", lambda kind: True, False,
         "쉬운 한국어 규칙에 가장 맞습니다. 판 머리 글꼴이 본문 글꼴로 바뀌어 각인 느낌은 줄어듭니다."),
        ("C", "값 판만 영어, 앱이 하는 일은 한국어", lambda kind: kind != "value", True,
         "FILM·TONE·WHITE BALANCE·WB SHIFT 는 카메라 값 이름이라 영어로 두고, 사진·버전·장소·저장할 슬롯·백업에서 복원·사진 출처는 한국어로 씁니다."),
    ]
    for key, name, ko_of, rec, say in opts:
        plates = "".join(
            label_plate(en, ko, ko_of(kind), SAMPLES[en]) for en, ko, kind in LABELS
        )
        tag = f'<i class="rec">{key} · 권장</i>' if rec else f"<i>{key}</i>"
        sections.append(
            f'<section class="sec"><div class="tag" style="margin-bottom:8px">{tag}{name}</div>'
            f'<p class="say">{say}</p><div class="opt">{plates}</div></section>'
        )
    body = f"""<div class="page">
  <div class="eyebrow">정할 것 C3 · 2026-12-04</div>
  <h1>판 제목의 영어 각인 글씨</h1>
  <p class="lede">실버 판 머리에 쓰는 글씨 열 가지를 세 안으로 나란히 그렸습니다(앱 코드의 <b>title:</b> 값 기준). 판 안의 값 줄은 예시입니다. 고른 안은 Figma 시안에도 같이 바꿉니다.</p>
  {"".join(sections)}
  <ul class="pts" style="max-width:980px"><li>숫자 글꼴(Barlow Condensed)에는 한글이 없어 한글 머리는 본문 글꼴로 그렸습니다.</li><li>FILM·TONE·WHITE BALANCE 판 머리의 오른쪽 숫자(바뀐 수 등)는 그대로입니다.</li></ul>
</div>"""
    return board("판 제목 글씨", LABEL_CSS, body, STATIC, 1920, 1320)


# ---------------------------------------------------------------- C4 parts

PARTS_CSS = """
.box{width:520px;display:flex;flex-direction:column;gap:12px}
.slotno{width:44px;height:44px;border-radius:8px;background:#201F1D;display:grid;place-items:center;font:700 18px 'Barlow Condensed',sans-serif}
.hrow{display:flex;gap:12px;align-items:center}
.pick{flex:1;display:flex;align-items:center;gap:8px;padding:0 12px;font-weight:700;font-size:15px}
.pick small{font:600 13px 'Barlow Condensed',sans-serif;letter-spacing:.06em;color:#9C9A96;font-weight:600}
.pick.cam{height:48px;background:#131210;border:1px solid #2F2D2B}
.pick.cam.loaded{background:#3B1E1A;border-color:transparent;box-shadow:inset 4px 0 #E85A47}
.pick.set{height:44px;background:#0B0A09;border:1px solid #262523;border-radius:8px}
.pick.one{height:44px;background:#0B0A09;border:1px solid #262523;border-radius:8px}
.pick.one.loaded{box-shadow:inset 3px 0 #E85A47;background:#201F1D}
.pick svg{margin-left:auto;color:#9C9A96;flex:none}
.menu{border:1px solid #2F2D2B;border-radius:12px;background:#201F1D;box-shadow:0 12px 32px rgba(0,0,0,.5);padding:4px 0}
.mi{height:40px;display:flex;align-items:center;gap:12px;padding:0 12px;font-size:14px}
.mi small{margin-left:auto;font:600 12px 'Barlow Condensed',sans-serif;letter-spacing:.06em;color:#9C9A96}
.mi .used{font:600 12px 'Barlow Condensed',sans-serif;color:#E85A47;margin-left:0}
.mi.on{background:#3B1E1A}
.mi .ck{width:16px;color:#E85A47}
.diff{max-width:520px;font-size:13px;line-height:20px;color:#9C9A96}
.diff td{padding:4px 10px 4px 0;vertical-align:top;border-top:1px solid #262523}
.diff td:first-child{color:#8A8781;white-space:nowrap}
"""

CHEV = (
    '<svg width="16" height="16" viewBox="0 0 256 256" aria-hidden="true" fill="none" stroke="currentColor" '
    'stroke-width="16" stroke-linecap="round" stroke-linejoin="round"><path d="m208 96-80 80-80-80"/></svg>'
)
CHECK = (
    '<svg width="16" height="16" viewBox="0 0 256 256" aria-hidden="true" fill="none" stroke="currentColor" '
    'stroke-width="20" stroke-linecap="round" stroke-linejoin="round"><path d="m40 144 56 56L216 80"/></svg>'
)

MENU_RECIPES = [
    ("Kodachrome 64", "CLASSIC CHROME", ""),
    ("Portra 400", "CLASSIC NEG", "C2"),
    ("Tri-X", "ACROS", ""),
    ("Superia", "PRO NEG STD", "C4, C6"),
]


def menu(style, picked=0):
    rows = []
    if style == "set":
        rows.append('<div class="mi"><span class="ck"></span>비워 둠</div>')
    for i, (n, f, used) in enumerate(MENU_RECIPES):
        on = i == picked
        if style == "cam":
            rows.append(f'<div class="mi">{n}<small>{f}</small></div>')
        else:
            ck = CHECK if on else ""
            u = f'<small class="used" style="margin-left:auto">{used}</small>' if used else ""
            fl = f'<small style="{"margin-left:12px" if used else ""}">{f}</small>'
            rows.append(f'<div class="mi{" on" if on else ""}"><span class="ck">{ck}</span>{n}{u}{fl}</div>')
    return f'<div class="menu">{"".join(rows)}</div>'


def pend_parts():
    cam = f"""<div class="fig box"><div class="tag"><i>지금 1</i>카메라 탭 · 슬롯 머리 <span style="color:#8A8781;font-weight:400;font-size:13px">slot_editor.dart</span></div>
  <div class="hrow"><span class="slotno">C3</span><div class="pick cam">Kodachrome 64<small>CLASSIC CHROME</small></div></div>
  <div class="hrow"><span class="slotno">C3</span><div class="pick cam loaded">Portra 400<small>CLASSIC NEG</small></div></div>
  {menu("cam")}
  <table class="diff"><tr><td>높이</td><td>48, 모서리 없음</td></tr><tr><td>넣은 뒤</td><td>빨간 바탕 + 왼쪽 굵은 막대 4</td></tr><tr><td>메뉴 줄</td><td>이름 · 필름. 지금 것 표시 없음, 비워 둠 없음</td></tr></table></div>"""
    st = f"""<div class="fig box"><div class="tag"><i>지금 2</i>세트 편집 · 슬롯 칸 <span style="color:#8A8781;font-weight:400;font-size:13px">loadout_editor_page.dart</span></div>
  <div class="hrow"><span class="slotno">C3</span><div class="pick set">Kodachrome 64{CHEV}</div></div>
  <div class="hrow"><span class="slotno">C3</span><div class="pick set" style="color:#9C9A96">비워 둠{CHEV}</div></div>
  {menu("set")}
  <table class="diff"><tr><td>높이</td><td>44, 반경 8, 우묵한 칸</td></tr><tr><td>넣은 뒤</td><td>따로 표시 없음</td></tr><tr><td>메뉴 줄</td><td>체크 · 이름 · 다른 슬롯 번호 · 필름. 맨 위 비워 둠</td></tr></table></div>"""
    one = f"""<div class="fig box"><div class="tag"><i class="rec">B · 권장</i>한 부품으로 · RecipePick</div>
  <div class="hrow"><span class="slotno">C3</span><div class="pick one">Kodachrome 64<small>CLASSIC CHROME</small>{CHEV}</div></div>
  <div class="hrow"><span class="slotno">C3</span><div class="pick one loaded">Portra 400<small>CLASSIC NEG</small>{CHEV}</div></div>
  {menu("one", picked=0)}
  <table class="diff"><tr><td>높이</td><td>44, 반경 8, 우묵한 칸(단추 높이 단계와 같음)</td></tr><tr><td>넣은 뒤</td><td>저장 전이면 왼쪽 빨간 막대 3 (판의 고른 줄과 같음)</td></tr><tr><td>메뉴 줄</td><td>체크 · 이름 · 다른 슬롯 번호 · 필름. 비워 둠은 세트에서만</td></tr></table></div>"""
    body = f"""<div class="page">
  <div class="eyebrow">정할 것 C4 · 2026-12-04</div>
  <h1>공용 부품 통일 · 레시피 고르기 칸</h1>
  <p class="lede">C4 는 레시피 고르기 칸, 빈 상태·오류 표시, 밀어 넣은 화면 제목을 묶을지 정하는 일입니다. 여기에는 그중 <b>레시피 고르기 칸</b>만 그렸습니다. 기록에는 "세 가지 모양"이라고 적혀 있는데, 코드에서 찾은 것은 아래 두 가지입니다. 세 번째는 찾지 못했습니다.</p>
  <section class="sec"><div class="row">{cam}{st}{one}</div></section>
  <section class="sec">
    <h2><small>고를 것</small>C4 를 어떻게 할지</h2>
    <ul class="pts" style="max-width:980px">
      <li><b>A 지금 그대로</b>: 두 칸은 하는 일이 조금 다릅니다(카메라는 바로 바꾸기, 세트는 비워 둘 수 있음).</li>
      <li><b>B 권장 · 따로 계획을 세워 한 부품으로</b>: 위 오른쪽 모양으로 고르기 칸을 묶고, 같은 계획에서 빈 상태·오류 표시(이미 EmptyState 로 일부 묶음)와 밀어 넣은 화면 제목(TitleRow)을 화면별로 맞춥니다.</li>
      <li><b>C 고르기 칸만 먼저</b>: 위 B 모양만 넣고 나머지는 뒤로 미룹니다.</li>
    </ul>
  </section>
</div>"""
    return board("레시피 고르기 칸", PARTS_CSS, body, STATIC, 1920, 1060)


# ---------------------------------------------------------------- E1 spacing

SPACING_CSS = """
.scale{display:flex;align-items:flex-end;gap:20px;margin:8px 0 0}
.st{display:flex;flex-direction:column;align-items:center;gap:8px;font:600 14px 'Barlow Condensed',sans-serif;color:#9C9A96}
.st i{display:block;background:#3B1E1A;border:1px solid #E85A47;border-radius:2px}
.st.new i{background:transparent;border-style:dashed}
.logp{position:relative;width:620px;border:1px solid #2F2D2B;border-radius:12px;background:#1A1917;padding:4px 0}
.ln{height:28px;display:flex;align-items:center;gap:10px;padding:0 12px;font-size:13px;white-space:nowrap;overflow:hidden}
.ln span{font:500 12px 'Barlow Condensed',sans-serif;color:#8A8781}
.cp{position:absolute;top:4px;right:4px;width:40px;height:40px;border-radius:8px;display:grid;place-items:center;color:#9C9A96;border:1px solid #2F2D2B}
.gap{position:absolute;top:0;bottom:0;right:0;width:48px;background:repeating-linear-gradient(135deg,rgba(232,90,71,.18) 0 4px,transparent 4px 8px);border-left:1px dashed #E85A47}
.code{font:13px ui-monospace,Menlo,monospace;color:#EDEDEB;background:#201F1D;border-radius:8px;padding:10px 12px;white-space:pre}
"""


def pend_spacing():
    steps = [2, 4, 8, 12, 16, 24, 32, 64]
    scale = "".join(
        f'<div class="st{" new" if s == 32 else ""}"><i style="width:{s}px;height:{s}px"></i>{s}</div>'
        for s in steps
    )
    lines = "".join(
        f'<div class="ln"><span>{t}</span>{m}</div>'
        for t, m in [
            ("07:01", "사용자 설정 읽기: 7ms, 왕복 182회"),
            ("07:00", "카메라 연결: X-T5"),
            ("06:58", "세트 저장: 여름 산책 → C1–C7"),
            ("06:57", "백업 남김: 2026-12-04 06:57"),
        ]
    )
    clip = (
        '<svg width="18" height="18" viewBox="0 0 256 256" aria-hidden="true" fill="none" stroke="currentColor" '
        'stroke-width="16" stroke-linecap="round" stroke-linejoin="round"><rect x="56" y="40" width="144" height="184" rx="8"/>'
        '<path d="M96 40V32h64v8M96 104h64M96 144h64"/></svg>'
    )
    body = f"""<div class="page">
  <div class="eyebrow">정할 것 E1 · 2026-12-04</div>
  <h1>간격 32 (AppSpacing.xxl)</h1>
  <p class="lede">코드에는 간격 <b>32</b> 가 있지만 design/README 의 간격 단계(2·4·8·12·16·24·64)와 Figma 에는 없습니다. 쓰는 곳은 한 군데로, 펼친 작업 기록의 오른쪽 여백(32 + 16 = 48)입니다. 복사 단추(40)에 글이 덮이지 않게 비워 둔 자리입니다.</p>
  <section class="sec"><div class="row">
    <div class="fig"><div class="tag"><i>지금 쓰는 곳</i>작업 기록 펼침 · log_panel.dart</div>
      <div class="logp">{lines}<span class="gap"></span><span class="cp">{clip}</span></div>
      <p class="say" style="margin:0">빗금이 오른쪽 여백 48 입니다.</p></div>
    <div class="fig"><div class="tag"><i>간격 단계</i>점선이 32</div><div class="scale">{scale}</div></div>
  </div></section>
  <section class="sec"><div class="row">
    <div class="fig" style="width:560px"><div class="tag"><i>A</i>단계에 32 를 넣음</div>
      <div class="code">간격 2 · 4 · 8 · 12 · 16 · 24 · 32 · 64</div>
      <ul class="pts"><li>README 단계와 Figma 변수 spacing/xxl 을 더합니다.</li><li>앞으로 24 와 64 사이를 고를 수 있습니다.</li></ul></div>
    <div class="fig" style="width:560px"><div class="tag"><i class="rec">B · 권장</i>코드에서 32 를 없앰</div>
      <div class="code">right: AppBreakpoints.iconSide + AppSpacing.sm   // 40 + 8 = 48</div>
      <ul class="pts"><li>여백은 "단추 폭 + 사이 간격"이라 그 뜻대로 적습니다. 보이는 모습은 그대로(48)입니다.</li><li>쓰는 곳이 한 군데뿐이라 단계를 늘릴 까닭이 약합니다.</li></ul></div>
  </div></section>
</div>"""
    return board("간격 32", SPACING_CSS, body, STATIC, 1920, 920)


BOARDS = {
    "PendMotion.dc.html": (pend_motion, "B2 이어지는 전환 · 사진 목록 → 상세, 세트 비교 줄", 2060),
    "PendLabels.dc.html": (pend_labels, "C3 판 제목 글씨 · 영어 / 한국어 / 값 판만 영어", 1320),
    "PendParts.dc.html": (pend_parts, "C4 공용 부품 · 레시피 고르기 칸 두 모양과 한 부품", 1060),
    "PendSpacing.dc.html": (pend_spacing, "E1 간격 32 · 단계에 넣을지, 코드에서 없앨지", 920),
}


def add_index(index_path):
    c = json.loads(index_path.read_text())
    pages = c.setdefault("pages", [])
    if not any(p["id"] == "pending" for p in pages):
        pages.insert(0, {"id": "pending", "name": "⓪ 남은 결정 B·C·E·F (2026-12-04)"})
    x = 0
    for name, (_, title, h) in BOARDS.items():
        c["boards"][name] = {
            "x": x, "y": 260, "w": 1920, "h": h, "title": title,
            "page": "pending", "expand": "fill", "is_interactive": True,
        }
        if name not in c["order"]:
            c["order"].append(name)
        x += 2000
    notes = c.setdefault("notes", {})
    notes["pending-1"] = {
        "x": 0, "y": 20, "kind": "title1", "maxW": 7920, "page": "pending",
        "text": "남은 결정 · B2 이어지는 전환 · C3 판 제목 글씨 · C4 공용 부품 · E1 간격 32",
    }
    notes["pending-2"] = {
        "x": 8080, "y": 260, "w": 520, "page": "pending", "fill": "orange",
        "text": (
            "이미 시안이 있는 남은 결정\n\n"
            "B1 팝업 움직임 → ⓪-2 움직임 2차 페이지의 PopupMotion\n"
            "F1 단추 자리 → ② 반영된 결정 페이지의 ButtonsScreen\n"
            "F2 연결 실패 카드·레시피 펼쳐 보기 → ButtonsScreen\n"
            "F3 연결 대기 넓은 배치 → ③ 화면 시안 페이지의 WaitScreen, ② 의 WideOptions 1-B\n"
            "F4 계정 잇기 → ⓪ Google 로그인 페이지의 AccountLink\n\n"
            "F 는 앱에 들어가 있고, 확정하면 Figma 에 옮깁니다.\n"
            "G1: 휴대폰 점검 4-4 의 \"미확인 구현 내용\"·배지가 어느 화면인지 알려 주세요."
        ),
    }
    order = c.setdefault("noteOrder", [])
    for n in ("pending-1", "pending-2"):
        if n not in order:
            order.insert(0, n)
    c["launch"] = {"view": "canvas", "page": "pending"}
    index_path.write_text(json.dumps(c, ensure_ascii=False, indent=1))


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1]) / "project"
    out.mkdir(parents=True, exist_ok=True)
    for name, (make, _, _) in BOARDS.items():
        (out / name).write_text(make())
    if "--index" in sys.argv[2:]:
        add_index(out / "canvas.json")


if __name__ == "__main__":
    main()
