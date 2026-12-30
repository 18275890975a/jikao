# -*- coding: utf-8 -*-
"""Generate the seed deck JSON consumed by the Flutter app.

Reads cached HTML snapshots (and one PDF) that contain the public regulation
text, normalises the OCR-ish text, splits it into articles grouped by
chapter/section, generates cloze ranges, and emits
assets/data/seed_data.json.

Run:  python tools/build_seed_data.py
"""
import json
import re
import sys
from pathlib import Path

try:
    from lxml import html as lhtml
except Exception:  # pragma: no cover
    lhtml = None

try:
    from pypdf import PdfReader
except Exception:  # pragma: no cover
    PdfReader = None


ROOT = Path(__file__).resolve().parent.parent
CACHED_ANGUI = ROOT / "tools" / "sources" / "angui.html"
CACHED_WEIGUI = ROOT / "tools" / "sources" / "weigui.html"
CACHED_JIGUI = ROOT / "tools" / "sources" / "jigui.pdf"
OUT = ROOT / "assets" / "data" / "seed_data.json"


# ---------------------------------------------------------------------------
# Chinese numerals
# ---------------------------------------------------------------------------
DIGITS = "零一二三四五六七八九"


def to_cn(n: int) -> str:
    if n == 0:
        return "零"

    def small(x: int) -> str:
        if x < 10:
            return DIGITS[x]
        if x == 10:
            return "十"
        tens, ones = divmod(x, 10)
        return ("" if tens == 1 else DIGITS[tens]) + "十" + (DIGITS[ones] if ones else "")

    if n < 100:
        return small(n)
    hundreds, rest = divmod(n, 100)
    base = DIGITS[hundreds] + "百"
    if rest == 0:
        return base
    if rest < 10:
        return base + "零" + DIGITS[rest]
    tens, ones = divmod(rest, 10)
    return base + DIGITS[tens] + "十" + (DIGITS[ones] if ones else "")


def char_class(ch: str) -> str:
    if ch == "一":
        # OCR sometimes turns 一 into a Japanese long-vowel mark / dash.
        return "[一ー―—]"
    return re.escape(ch)


def article_pattern(n: int) -> re.Pattern:
    body = "".join(char_class(c) for c in to_cn(n))
    return re.compile(r"第\s*" + body + r"\s*条")


# ---------------------------------------------------------------------------
# HTML text extraction
# ---------------------------------------------------------------------------
BLOCK_TAGS = {"p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "li", "tr", "section", "td"}


def extract_blocks(html_text: str) -> list[str]:
    doc = lhtml.fromstring(html_text)
    containers = doc.xpath("//*[contains(@class,'ans-cc')]")
    if not containers:
        containers = doc.xpath("//*[contains(@class,'fanyaPreview')]")
    el = containers[0]
    out = []

    def is_block(e):
        return e.tag in BLOCK_TAGS

    for e in el.iter():
        if is_block(e):
            if any(is_block(c) for c in e.iterdescendants()):
                continue
            t = "".join(e.itertext())
            t = re.sub(r"\s+", " ", t).strip()
            if t:
                out.append(t)
    return out


HEADING_RE = re.compile(r"第[一二三四五六七八九十]+[章节]")
ARTICLE_RE = re.compile(r"第[一二三四五六七八九十〇零ー―—]+条")


def split_heading_block(block: str):
    """Return (heading_events, remaining_text)."""
    # Article 22 in the 安规 source lost its leading 第 (OCR).
    if block.startswith("二十二条"):
        block = "第" + block
    markers = list(HEADING_RE.finditer(block))
    if not markers:
        return [], block
    # Only treat as a heading-only block when it does not contain an article.
    if ARTICLE_RE.search(block):
        return [], block
    events = []
    for i, m in enumerate(markers):
        start = m.end()
        end = markers[i + 1].start() if i + 1 < len(markers) else len(block)
        title = block[start:end].strip()
        title = re.sub(r"\s+", "", title)
        kind = "chapter" if m.group(0).endswith("章") else "section"
        events.append((kind, title, m.group(0)))
    return events, ""


# ---------------------------------------------------------------------------
# text normalisation / OCR fixups
# ---------------------------------------------------------------------------
FIXUPS = [
    ("检査", "检查"),
    ("暸望", "瞭望"),
    ("侵人", "侵入"),
    ("装臵", "装置"),
    ("设臵", "设置"),
    ("配臵", "配置"),
    ("处臵", "处置"),
    ("撒至安全", "撤至安全"),
    ("未撒至", "未撤至"),
    ("倒闻", "倒闸"),
    ("第一百ー十条", "第一百一十一条"),
]


def normalize(text: str) -> str:
    text = re.sub(r"\s+", " ", text).strip()
    for a, b in FIXUPS:
        text = text.replace(a, b)
    return text


# ---------------------------------------------------------------------------
# parse articles from blocks
# ---------------------------------------------------------------------------
def parse_articles(blocks: list[str], total: int):
    events = []  # (kind, payload)
    for block in blocks:
        heads, rest = split_heading_block(block)
        if heads:
            for kind, title, raw in heads:
                events.append(("heading", (kind, title)))
        if rest:
            events.append(("text", normalize(rest)))

    # big string + map text event offsets to current group state
    big = ""
    text_spans = []  # (start, end, chapter_title, section_title)
    chapter = None
    section = None
    for kind, payload in events:
        if kind == "heading":
            k, title = payload
            if k == "chapter":
                chapter = title
                section = None
            else:
                section = title
        else:
            start = len(big)
            big += payload
            text_spans.append((start, len(big), chapter, section))

    def group_at(pos: int):
        for start, end, ch, sec in text_spans:
            if start <= pos < end:
                return ch, sec
        return chapter, section

    matches = {}  # n -> (marker_start, marker_end)
    pos = 0
    missing = []
    for n in range(1, total + 1):
        pat = article_pattern(n)
        m = pat.search(big, pos)
        if not m:
            missing.append(n)
            continue
        start = m.start()
        end = m.end()
        matches[n] = (start, end)
        pos = end

    articles = {}
    keys = sorted(matches.keys())
    for i, n in enumerate(keys):
        start, end = matches[n]
        body_end = matches[keys[i + 1]][0] if i + 1 < len(keys) else len(big)
        body = big[end:body_end]
        body = normalize(body)
        ch, sec = group_at(start)
        articles[n] = {"title": f"第{to_cn(n)}条", "body": body, "chapter": ch, "section": sec}

    return articles, missing


# ---------------------------------------------------------------------------
# cloze generation
# ---------------------------------------------------------------------------
UNIT_NUM_RE = re.compile(
    r"\d+(?:\.\d+)?\s*(?:kV|km/h|km|mm|m²|mm²|kg|min|h|MΩ|Ω|V|kN|℃|°|%|级|名|人|个|天|个月|年|条|股道|跨距|m|次|小时|分钟|工作日)"
)
KEY_PHRASES = [
    "禁止", "严禁", "必须", "不得", "不准", "方可", "危及人身", "行车安全", "设备安全",
    "带电设备", "停电作业", "间接带电作业", "高空作业", "工作领导人", "工作票签发人",
    "安全等级", "安全技术教育", "接地线", "验电", "绝缘工具", "安全带", "邻线", "封锁",
    "停电", "送电", "天窗", "命令票", "倒闸", "供电调度员", "调度命令", "安全距离",
    "监护人员", "工作票", "作业命令", "断路器", "验电器", "绝缘手套", "绝缘靴",
]


def pick_clozes(text: str, limit: int) -> list[tuple[int, int]]:
    candidates = []
    for m in UNIT_NUM_RE.finditer(text):
        candidates.append((m.start(), m.end(), 0))
    for kw in KEY_PHRASES:
        idx = 0
        while True:
            i = text.find(kw, idx)
            if i < 0:
                break
            candidates.append((i, i + len(kw), 1))
            idx = i + 1
    # sort by priority then position, prefer numeric + units first
    candidates.sort(key=lambda x: (x[2], x[0]))

    chosen = []
    for s, e, _p in candidates:
        if any(s < ce and e > cs for cs, ce in chosen):
            continue
        chosen.append((s, e))
        if len(chosen) >= limit:
            break
    chosen.sort()
    return chosen


def cloze_limit(text: str) -> int:
    n = len(text)
    if n < 40:
        return 1
    if n < 140:
        return 2
    return 3


# ---------------------------------------------------------------------------
# overrides for the visible / known-bad articles
# ---------------------------------------------------------------------------
ANGUI_BODY_OVERRIDES = {
    6: "从事普速铁路接触网运行和检修工作的人员，实行安全等级制度经过考试评定安全等级，取得《普速铁路供电安全合格证》之后，方准参加与所取得的安全等级相适应的工作。每年定期按表1要求进行一次安全考试并签发《普速铁路供电安全合格证》。",
    116: "本规则自2017年4月1日起施行。原铁道部印发的《接触网安全工作规程》（铁运〔2007〕69号）同时停止执行。",
}
ANGUI_CLOZE_OVERRIDES = {
    1: ["运行和检修", "人身、行车和设备安全"],
}


def make_clozes(text: str, manual: list[str] | None) -> list[dict]:
    ranges = []
    if manual:
        for seg in manual:
            i = text.find(seg)
            if i >= 0:
                ranges.append((i, i + len(seg)))
    else:
        ranges = pick_clozes(text, cloze_limit(text))
    return [{"start": s, "end": e} for s, e in ranges]


# ---------------------------------------------------------------------------
# deck builders
# ---------------------------------------------------------------------------
def build_angui(blocks):
    total = 116
    articles, missing = parse_articles(blocks, total)
    # apply overrides
    for n, body in ANGUI_BODY_OVERRIDES.items():
        if n in articles:
            articles[n]["body"] = body
    cards = []
    for n in range(1, total + 1):
        a = articles[n]
        manual = ANGUI_CLOZE_OVERRIDES.get(n)
        cards.append({
            "id": f"angui-{n:03d}",
            "title": a["title"],
            "question": a["title"],
            "answer": a["body"],
            "groupRef": None,
            "clozeRanges": make_clozes(a["body"], manual),
            "masteryLevel": 0,
            "starred": False,
            "wrong": False,
            "note": "",
            "dueInDays": None,
            "_ch": a["chapter"],
            "_sec": a["section"],
        })
    return cards, missing


def build_weigui(blocks):
    total = 176
    articles, missing = parse_articles(blocks, total)
    placeholder = "（本条在本公开资料中为表格或图示，未以文本形式收录，请以《普速铁路接触网运行维修规则》官方文本为准。）"
    for n in range(100, 110):
        if n not in articles:
            articles[n] = {"title": f"第{to_cn(n)}条", "body": placeholder, "chapter": "维修技术标准", "section": "接触悬挂"}
    cards = []
    for n in range(1, total + 1):
        a = articles[n]
        cards.append({
            "id": f"weigui-{n:03d}",
            "title": a["title"],
            "question": a["title"],
            "answer": a["body"],
            "groupRef": None,
            "clozeRanges": make_clozes(a["body"], None),
            "masteryLevel": 0,
            "starred": False,
            "wrong": False,
            "note": "",
            "dueInDays": None,
            "_ch": a["chapter"],
            "_sec": a["section"],
        })
    return cards, missing


def build_jigui():
    if PdfReader is None:
        return [], []
    reader = PdfReader(str(CACHED_JIGUI))
    articles = {
        139: "牵引供电设备应包括变电设备（变电所、开闭所、分区所、自耦变压器所）、接触网、远动系统等。",
        140: "牵引供电设备应保证不间断行车的可靠供电。当一个牵引变电所不能正常供电时，相邻牵引变电所应能越区供电。运行期间平均功率因数不低于0.9。牵引变电所须具备双电源、双回路受电。牵引变压器采用固定备用方式并具备自动投切功能。供电设备应有过电压、过电流、短路及无压释放等保护装置。禁止由馈电线和区间接触网引接非牵引负荷，如确需由车站接触网引接非牵引负荷时，须经铁路局批准。",
        141: "接触网标称电压值为25kV，最高工作电压为27.5kV，短时（5min）最高工作电压为29kV，最低工作电压为19kV。",
        142: "接触网一般采用链型悬挂方式，接触线一般采用铜合金材质。",
        143: "接触线距钢轨顶面的高度不超过6500mm；在区间和中间站，不小于5700mm；在编组站、区段站和个别较大的中间站站场，不小于6200mm；双层集装箱运输的线路，不小于6330mm。接触网支柱内缘至线路中心水平距离为直线区段不小于2440mm；曲线区段应根据建筑接近限界的规定加宽。",
        144: "接触网支柱侧面限界应符合规定：直线区段通行超限货物列车的正线或站线支柱侧面限界必须大于2440mm，不通行超限货物列车的站线支柱侧面限界必须大于2150mm；曲线区段按《标准轨距铁路建筑限界》的规定加宽；采用大型机械化养护的路基地段不应小于3100mm；牵出线处不应小于3500mm，困难情况下不应小于3100mm。",
        145: "直线区段，接触线应按“之”字形布置，支柱处的拉出值宜采用200～300mm；曲线区段，接触线一般由受电弓中心向外侧拉出，并宜使接触线与受电弓中心点的轨迹相割。",
        146: "受电弓交换处接触导线的衔接重叠有效长度不得小于60m。",
    }
    cards = []
    for n in range(139, 147):
        body = articles[n]
        cards.append({
            "id": f"jigui-{n:03d}",
            "title": f"第{n}条",
            "question": f"第{n}条",
            "answer": body,
            "groupRef": None,
            "clozeRanges": make_clozes(body, None),
            "masteryLevel": 0,
            "starred": False,
            "wrong": False,
            "note": "",
            "dueInDays": None,
            "_ch": "牵引供电",
            "_sec": None,
        })
    return cards, []


# ---------------------------------------------------------------------------
# group tree construction (flat list with parentId)
# ---------------------------------------------------------------------------
def build_groups(cards):
    # chapter -> {id, name, order}; sections live under chapters
    chapters = []
    chapter_ids = {}
    sections = []  # (parentId, name, order)
    section_key = {}
    order = 0

    def chapter_id(name):
        if name not in chapter_ids:
            cid = f"ch-{len(chapters) + 1}"
            chapter_ids[name] = cid
            chapters.append({"id": cid, "name": name, "parentId": None, "order": len(chapters)})
        return chapter_ids[name]

    def section_id(ch_name, sec_name):
        pid = chapter_id(ch_name)
        key = (ch_name, sec_name)
        if key not in section_key:
            sid = f"sec-{len(sections) + 1}"
            section_key[key] = sid
            sections.append({"id": sid, "name": sec_name, "parentId": pid, "order": len(sections)})
        return section_key[key]

    for c in cards:
        ch = c["_ch"]
        sec = c["_sec"]
        if not ch:
            ch = "其他"
        if sec:
            c["groupRef"] = section_id(ch, sec)
        else:
            c["groupRef"] = chapter_id(ch)

    groups = sorted(chapters, key=lambda g: g["order"]) + sorted(sections, key=lambda g: g["order"])
    return groups


# ---------------------------------------------------------------------------
# seed progress flags
# ---------------------------------------------------------------------------
def apply_seed_flags(cards, deck_id):
    if deck_id == "angui":
        # first card 60%, second 20% (both due); 20 new quota handled by deck.newLimit
        if len(cards) > 0:
            cards[0]["masteryLevel"] = 3
            cards[0]["dueInDays"] = 0
        if len(cards) > 1:
            cards[1]["masteryLevel"] = 1
            cards[1]["dueInDays"] = 0
        # one wrong card for the 错题 filter
        if len(cards) > 19:
            cards[19]["wrong"] = True
    elif deck_id == "weigui":
        for i, lvl in zip([0, 1, 2], [2, 1, 1]):
            if i < len(cards):
                cards[i]["masteryLevel"] = lvl
                cards[i]["dueInDays"] = 0
    elif deck_id == "jigui":
        if len(cards) > 0:
            cards[0]["masteryLevel"] = 2
            cards[0]["dueInDays"] = 0
    for c in cards:
        c.pop("_ch", None)
        c.pop("_sec", None)
    return cards


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
def main():
    if lhtml is None:
        print("lxml missing", file=sys.stderr)
        return 2

    src = ROOT / "tools" / "sources"
    src.mkdir(parents=True, exist_ok=True)

    # move cached temp files into sources if present (keeps repo self-contained)
    for tmp, dest in [
        (ROOT / ".tmp_mooc.html", CACHED_ANGUI),
        (ROOT / ".tmp_weigui.html", CACHED_WEIGUI),
        (ROOT / ".tmp_jigui.pdf", CACHED_JIGUI),
    ]:
        if tmp.exists() and not dest.exists():
            tmp.rename(dest)

    if not CACHED_ANGUI.exists() or not CACHED_WEIGUI.exists():
        print("Missing cached HTML sources; fetch them first.", file=sys.stderr)
        return 2

    angui_blocks = extract_blocks(CACHED_ANGUI.read_text(encoding="utf-8", errors="replace"))
    weigui_blocks = extract_blocks(CACHED_WEIGUI.read_text(encoding="utf-8", errors="replace"))

    angui_cards, angui_missing = build_angui(angui_blocks)
    weigui_cards, weigui_missing = build_weigui(weigui_blocks)
    jigui_cards, jigui_missing = build_jigui()

    decks = []
    for deck_id, name, icon, desc, new_limit, cards in [
        ("angui", "安规（标记）", "🛡️", "《普速铁路接触网安全工作规则》(TG/GD115-2017) 全文挖空卡片", 20, angui_cards),
        ("weigui", "维规", "⚙️", "《普速铁路接触网运行维修规则》(TG/GD116-2017) 全文卡片", 20, weigui_cards),
        ("jigui", "技规供电部分", "🚆", "《铁路技术管理规程》牵引供电部分要点卡片（示例摘录）", 8, jigui_cards),
    ]:
        groups = build_groups(cards)
        apply_seed_flags(cards, deck_id)
        decks.append({
            "id": deck_id,
            "name": name,
            "icon": icon,
            "description": desc,
            "newLimit": new_limit,
            "groups": groups,
            "cards": cards,
        })

    doc = {
        "schemaVersion": 1,
        "source": {
            "angui": "https://www.nra.gov.cn/xxgk/gkml/ztjg/gfzd/gfxw/202204/t20220405_289419.shtml",
            "weigui": "公开课程《接触网结构与检修实训》章节内容",
            "jigui": "《铁路技术管理规程》牵引供电部分（示例摘录）",
            "note": "内容为公开规章摘录，OCR 转写可能有个别字误差，请以官方出版物为准。",
        },
        "decks": decks,
    }

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(doc, ensure_ascii=False, indent=2), encoding="utf-8")

    print("=== SUMMARY ===")
    for d in decks:
        print(f"{d['name']}: {len(d['cards'])} cards, {len(d['groups'])} groups")
    print("angui missing articles:", angui_missing)
    print("weigui missing articles:", weigui_missing)
    print("jigui missing articles:", jigui_missing)
    print("written:", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
