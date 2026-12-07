"""Builds 4 HUD overlays (HTML) on top of the Blender renders and screenshots them with Playwright."""
import pathlib, asyncio
from playwright.async_api import async_playwright

HERE = pathlib.Path(__file__).parent
OUT = HERE / "out"; OUT.mkdir(exist_ok=True)

# ---------- icons (64x64 viewBox) ----------
ICON = {
"coin": '<circle cx="32" cy="32" r="26" fill="#f6c443" stroke="#b9801f" stroke-width="5"/><circle cx="32" cy="32" r="16" fill="none" stroke="#e0a52c" stroke-width="4"/><path d="M32 22l3 7 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1z" fill="#fff3c4"/>',
"sun": '<circle cx="32" cy="32" r="13" fill="#ffc93c" stroke="#e59a1e" stroke-width="3"/>' + "".join(f'<rect x="30" y="4" width="4" height="10" rx="2" fill="#ffb21e" transform="rotate({a} 32 32)"/>' for a in range(0,360,45)),
"moon": '<path d="M40 8a24 24 0 1 0 16 38A20 20 0 0 1 40 8z" fill="#ffe08a" stroke="#d9a740" stroke-width="3"/><circle cx="22" cy="30" r="3" fill="#e9c76c"/><circle cx="30" cy="44" r="2.5" fill="#e9c76c"/>',
"bolt": '<path d="M36 4L12 36h16l-4 24 26-34H33z" fill="#7ed957" stroke="#3f8f2e" stroke-width="3" stroke-linejoin="round"/>',
"hoe": '<rect x="29" y="14" width="6" height="46" rx="3" fill="#a8703f" transform="rotate(35 32 32)"/><path d="M14 10h22l-4 10H16z" fill="#9aa6b2" stroke="#5f6b76" stroke-width="2.5" stroke-linejoin="round"/>',
"can": '<path d="M14 26h28v26a4 4 0 0 1-4 4H18a4 4 0 0 1-4-4z" fill="#62a8d8" stroke="#2f6f9e" stroke-width="3"/><path d="M42 32l14-10v6l-12 12" fill="#62a8d8" stroke="#2f6f9e" stroke-width="3" stroke-linejoin="round"/><path d="M18 26a10 10 0 0 1 20 0" fill="none" stroke="#2f6f9e" stroke-width="4"/><circle cx="57" cy="20" r="2" fill="#9fd6ff"/><circle cx="60" cy="27" r="2" fill="#9fd6ff"/>',
"sickle": '<rect x="9" y="36" width="8" height="24" rx="3" fill="#a8703f" transform="rotate(-30 13 48)"/><path d="M18 40C14 20 30 6 50 10c-14 4-24 14-24 30z" fill="#c9d3dc" stroke="#6b7884" stroke-width="3" stroke-linejoin="round"/>',
"seeds": '<path d="M18 20h28l4 34a4 4 0 0 1-4 4H18a4 4 0 0 1-4-4z" fill="#e7c98f" stroke="#a37a3c" stroke-width="3"/><path d="M20 20l4-8h16l4 8" fill="#d9b06a" stroke="#a37a3c" stroke-width="3" stroke-linejoin="round"/><circle cx="26" cy="38" r="3" fill="#7a4a24"/><circle cx="36" cy="34" r="3" fill="#7a4a24"/><circle cx="34" cy="46" r="3" fill="#7a4a24"/>',
"axe": '<rect x="29" y="8" width="6" height="50" rx="3" fill="#a8703f" transform="rotate(25 32 32)"/><path d="M30 10c10-4 22 2 24 12l-18 6z" fill="#9aa6b2" stroke="#5f6b76" stroke-width="3" stroke-linejoin="round"/>',
"wheat": '<path d="M32 60V22" stroke="#c4862c" stroke-width="4" stroke-linecap="round"/>' + "".join(f'<ellipse cx="{32+s*7}" cy="{y}" rx="5" ry="9" fill="#f4c34f" stroke="#c4862c" stroke-width="2" transform="rotate({s*30} {32+s*7} {y})"/>' for s in (-1,1) for y in (24,36,48)) + '<ellipse cx="32" cy="14" rx="5" ry="9" fill="#f4c34f" stroke="#c4862c" stroke-width="2"/>',
"carrot": '<path d="M20 22l26 6-24 30c-6 2-10-2-8-8z" fill="#f28b2c" stroke="#b5571a" stroke-width="3" stroke-linejoin="round"/><path d="M34 24c0-10 4-16 10-18M38 26c4-8 10-10 16-8M36 25c-6-6-8-12-6-18" stroke="#4fae3c" stroke-width="5" stroke-linecap="round" fill="none"/>',
"egg": '<ellipse cx="32" cy="36" rx="17" ry="22" fill="#fff8ea" stroke="#c9ab7c" stroke-width="3"/><ellipse cx="25" cy="28" rx="4" ry="7" fill="#fff" opacity=".9"/>',
"milk": '<path d="M22 14h20v8l6 10v24a4 4 0 0 1-4 4H20a4 4 0 0 1-4-4V32l6-10z" fill="#fdfdfb" stroke="#8aa1b5" stroke-width="3" stroke-linejoin="round"/><rect x="16" y="36" width="32" height="12" fill="#7ab8e8"/><rect x="20" y="8" width="24" height="7" rx="2" fill="#e55b4b"/>',
"pumpkin": '<ellipse cx="32" cy="38" rx="24" ry="18" fill="#f28b2c" stroke="#b5571a" stroke-width="3"/><path d="M32 20v36M20 24c-6 8-6 22 0 30M44 24c6 8 6 22 0 30" stroke="#d06a1e" stroke-width="3" fill="none"/><path d="M32 22c0-8 4-12 8-14" stroke="#4f8f3a" stroke-width="5" stroke-linecap="round" fill="none"/>',
"tomato": '<circle cx="32" cy="36" r="20" fill="#e5443a" stroke="#a52a22" stroke-width="3"/><path d="M22 18l10 6 10-6-4 8 8 2-14 2-14-2 8-2z" fill="#4fae3c"/><ellipse cx="24" cy="32" rx="4" ry="6" fill="#ff8b7f" opacity=".7"/>',
"heart": '<path d="M32 56S8 41 8 24a12 12 0 0 1 24-4 12 12 0 0 1 24 4c0 17-24 32-24 32z" fill="#ff6b81" stroke="#c43a55" stroke-width="3"/><ellipse cx="20" cy="24" rx="4" ry="6" fill="#ffb3c0"/>',
"heart_o": '<path d="M32 56S8 41 8 24a12 12 0 0 1 24-4 12 12 0 0 1 24 4c0 17-24 32-24 32z" fill="#f2e2d2" stroke="#c9a98a" stroke-width="3"/>',
"cloud": '<path d="M18 46h30a10 10 0 0 0 0-20 14 14 0 0 0-27-2 11 11 0 0 0-3 22z" fill="#fff" stroke="#b8c7d6" stroke-width="3"/>',
"bag": '<path d="M14 24h36l-3 32H17z" fill="#d98b4a" stroke="#93542a" stroke-width="3" stroke-linejoin="round"/><path d="M24 24v-6a8 8 0 0 1 16 0v6" stroke="#93542a" stroke-width="4" fill="none"/>',
"map": '<path d="M8 14l16-6 16 6 16-6v42l-16 6-16-6-16 6z" fill="#e9dcb8" stroke="#8a6a3f" stroke-width="3" stroke-linejoin="round"/><path d="M24 8v42M40 14v42" stroke="#8a6a3f" stroke-width="3"/><circle cx="32" cy="30" r="5" fill="#e5443a"/>',
"gear": '<circle cx="32" cy="32" r="12" fill="none" stroke="#8a6a3f" stroke-width="8"/>' + "".join(f'<rect x="28" y="4" width="8" height="12" rx="2" fill="#8a6a3f" transform="rotate({a} 32 32)"/>' for a in range(0,360,60)),
"bed": '<rect x="8" y="30" width="48" height="16" rx="4" fill="#7da7d9" stroke="#3d6596" stroke-width="3"/><rect x="12" y="22" width="14" height="10" rx="4" fill="#fff" stroke="#3d6596" stroke-width="3"/><path d="M8 46v8M56 46v8" stroke="#6b4528" stroke-width="5" stroke-linecap="round"/>',
"check": '<circle cx="32" cy="32" r="26" fill="#7ed957" stroke="#3f8f2e" stroke-width="4"/><path d="M20 33l8 8 16-18" stroke="#fff" stroke-width="7" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
"box": '<circle cx="32" cy="32" r="24" fill="#fff6e4" stroke="#c9a98a" stroke-width="4"/>',
}
def ic(name, size=40, extra=""):
    return f'<svg class="ic" width="{size}" height="{size}" viewBox="0 0 64 64" {extra}>{ICON[name]}</svg>'

CSS = """
@font-face{font-family:Fredoka;src:url(fredoka-latin-500-normal.woff2);font-weight:500}
@font-face{font-family:Fredoka;src:url(fredoka-latin-600-normal.woff2);font-weight:600}
@font-face{font-family:Fredoka;src:url(fredoka-latin-700-normal.woff2);font-weight:700}
@font-face{font-family:Nunito;src:url(nunito-latin-700-normal.woff2);font-weight:700}
@font-face{font-family:Nunito;src:url(nunito-latin-800-normal.woff2);font-weight:800}
*{box-sizing:border-box;margin:0;padding:0}
body{width:1920px;height:1080px;overflow:hidden;font-family:Fredoka,sans-serif;color:#5a3a22}
.bg{position:absolute;inset:0;background-size:cover}
.vig{position:absolute;inset:0;background:radial-gradient(ellipse at center,transparent 60%,rgba(80,45,20,.18) 100%)}
.panel{position:absolute;background:#fff7e8;border:4px solid #8a5a36;border-radius:22px;box-shadow:0 6px 0 #6b4326,0 14px 24px rgba(60,30,10,.25)}
.pill{position:absolute;display:flex;align-items:center;gap:10px;background:#fff7e8;border:4px solid #8a5a36;border-radius:40px;padding:6px 22px 6px 8px;box-shadow:0 5px 0 #6b4326,0 10px 18px rgba(60,30,10,.22);font-weight:700;font-size:30px}
.ic{display:block;flex:none}
.small{font-family:Nunito;font-weight:800;font-size:17px;letter-spacing:.5px;color:#a0714a;text-transform:uppercase}
.bar{height:18px;border-radius:10px;background:#ecdcc4;border:3px solid #8a5a36;overflow:hidden}
.bar>i{display:block;height:100%;border-radius:6px}
.hot{position:absolute;left:50%;bottom:26px;transform:translateX(-50%);display:flex;gap:10px;padding:12px 14px;background:#fff7e8;border:4px solid #8a5a36;border-radius:26px;box-shadow:0 6px 0 #6b4326,0 14px 24px rgba(60,30,10,.25)}
.slot{position:relative;width:84px;height:84px;border-radius:16px;background:#f3e3c8;border:3px solid #d8bd95;display:flex;align-items:center;justify-content:center}
.slot.sel{background:#ffe9a8;border:4px solid #f0a529;box-shadow:0 0 0 4px #fff3cc;transform:translateY(-8px)}
.slot .n{position:absolute;right:6px;bottom:2px;font-weight:700;font-size:20px;color:#5a3a22;text-shadow:0 2px 0 #fff7e8}
.slot .k{position:absolute;left:7px;top:3px;font-family:Nunito;font-weight:800;font-size:14px;color:#b38a63}
.tag{position:absolute;transform:translate(-50%,-100%);background:#fff7e8;border:3px solid #8a5a36;border-radius:16px;padding:4px 14px;font-weight:600;font-size:22px;white-space:nowrap;box-shadow:0 4px 0 #6b4326}
.tag:after{content:"";position:absolute;left:50%;bottom:-12px;transform:translateX(-50%);border:9px solid transparent;border-top-color:#8a5a36}
.float{position:absolute;transform:translate(-50%,-50%);display:flex;align-items:center;gap:6px;font-weight:700;font-size:34px;color:#fff;text-shadow:0 3px 0 #8a5a36,0 0 8px rgba(90,58,34,.6),3px 0 0 #8a5a36,-3px 0 0 #8a5a36,0 -3px 0 #8a5a36}
.btn{display:inline-flex;align-items:center;gap:10px;padding:10px 26px;border-radius:18px;font-weight:700;font-size:26px;color:#fff;border:4px solid #3f8f2e;background:#6cc24a;box-shadow:0 5px 0 #3f8f2e}
.btn.alt{background:#f2e2c8;color:#6b4326;border-color:#a37a50;box-shadow:0 5px 0 #a37a50}
.key{display:inline-flex;align-items:center;justify-content:center;width:38px;height:38px;border-radius:10px;background:#5a3a22;color:#fff7e8;font-weight:700;font-size:22px;box-shadow:0 3px 0 #2e1c10}
.logo{position:absolute;font-weight:700;font-size:30px;color:#fff;text-shadow:0 3px 0 #b5571a,3px 0 0 #b5571a,-3px 0 0 #b5571a,0 -3px 0 #b5571a,0 6px 10px rgba(0,0,0,.2)}
.logo b{color:#ffd65a}
.task{display:flex;align-items:center;gap:12px;font-size:23px;font-weight:600;padding:9px 0;border-top:2px dashed #e2cba8}
.task:first-of-type{border-top:none}
.task .p{margin-left:auto;font-family:Nunito;font-weight:800;font-size:20px;color:#a0714a}
.task.done{color:#9b8a78;text-decoration:line-through}
"""

def top_bar(season, day, time, wicon, coins, energy, evening=False):
    tint = "#ffe2a8" if not evening else "#d9d2f5"
    return f"""
<div class="panel" style="left:28px;top:24px;width:330px;height:118px;display:flex;align-items:center;gap:16px;padding:0 20px">
  <div style="width:80px;height:80px;border-radius:50%;background:{tint};display:flex;align-items:center;justify-content:center;border:3px solid #e2c193">{ic(wicon,62)}</div>
  <div><div class="small">{season}</div><div style="font-weight:700;font-size:34px;line-height:1.05">Day {day}</div>
  <div style="font-weight:600;font-size:22px;color:#8a5a36">{time}</div></div>
</div>
<div class="pill" style="right:30px;top:30px">{ic('coin',48)}{coins}</div>
<div class="panel" style="right:30px;top:104px;width:270px;height:62px;display:flex;align-items:center;gap:10px;padding:0 14px;border-radius:32px">
  {ic('bolt',38)}<div class="bar" style="flex:1"><i style="width:{energy}%;background:linear-gradient(#9be86f,#5fbf3e)"></i></div>
  <span style="font-weight:700;font-size:22px">{energy}</span>
</div>
<div style="position:absolute;right:318px;top:30px;display:flex;gap:12px">
  <div class="pill" style="position:relative;padding:8px">{ic('bag',44)}</div>
  <div class="pill" style="position:relative;padding:8px">{ic('map',44)}</div>
  <div class="pill" style="position:relative;padding:8px">{ic('gear',44)}</div>
</div>
"""

def hotbar(sel, items):
    s = ""
    for i,(icon,n) in enumerate(items):
        s += f'<div class="slot {"sel" if i==sel else ""}"><span class="k">{i+1}</span>{ic(icon,58)}{f"<span class=n>{n}</span>" if n else ""}</div>'
    return f'<div class="hot">{s}</div>'

TOOLS = [("hoe",""),("can",""),("sickle",""),("axe",""),("seeds","24"),("wheat","38"),("carrot","12"),("egg","5")]

def page(bg, body):
    return f"<!doctype html><html><head><meta charset=utf-8><style>{CSS}</style></head><body><div class=bg style=\"background-image:url({bg})\"></div><div class=vig></div>{body}</body></html>"

# ---------------- SHOT 1: overview ----------------
s1 = top_bar("Summer", 12, "7:40 AM", "sun", "1,240", 92) + hotbar(0, TOOLS) + f"""
<div class="tag" style="left:988px;top:138px">Big Red Barn</div>
<div class="tag" style="left:1262px;top:250px">Home</div>
<div class="tag" style="left:1450px;top:354px">Windmill</div>
<div class="tag" style="left:537px;top:430px;background:#ffe9a8">You</div>
<div class="panel" style="left:28px;top:176px;width:392px;padding:18px 22px">
  <div style="display:flex;align-items:center;gap:10px;margin-bottom:6px"><div class="small" style="font-size:19px">Today's chores</div></div>
  <div class="task done">{ic('check',30)}Feed the animals<span class="p">3/3</span></div>
  <div class="task">{ic('wheat',30)}Harvest wheat<span class="p">14/40</span></div>
  <div class="task">{ic('egg',30)}Collect eggs<span class="p">2/5</span></div>
  <div class="task">{ic('pumpkin',30)}Ship 6 pumpkins<span class="p">0/6</span></div>
</div>
<div class="panel" style="left:50%;top:26px;transform:translateX(-50%);padding:10px 28px;border-radius:30px;display:flex;align-items:center;gap:12px;font-weight:600;font-size:25px">
  {ic('sun',34)} Good morning! The wheat is golden and ready.
</div>
<div class="logo" style="right:36px;bottom:30px">Pocket <b>Acres</b></div>
"""

# ---------------- SHOT 2: harvest ----------------
TOOLS2 = [("hoe",""),("can",""),("sickle",""),("axe",""),("seeds","24"),("wheat","41"),("carrot","12"),("egg","5")]
s2 = top_bar("Summer", 12, "9:15 AM", "sun", "1,240", 74) + hotbar(2, TOOLS2) + f"""
<div class="float" style="left:770px;top:210px">+3 {ic('wheat',46)}</div>
<div class="float" style="left:700px;top:290px;font-size:26px;opacity:.75">+1 ★</div>
<div class="panel" style="left:1030px;top:410px;width:350px;padding:16px 20px">
  <div style="display:flex;align-items:center;gap:14px">
    <div style="width:70px;height:70px;border-radius:16px;background:#ffeab0;display:flex;align-items:center;justify-content:center;border:3px solid #e8c56c">{ic('wheat',56)}</div>
    <div><div style="font-weight:700;font-size:28px">Golden Wheat</div>
    <div style="font-size:20px;color:#f0a529;letter-spacing:2px">★★★<span style="color:#e2cba8">★★</span></div></div>
  </div>
  <div style="margin-top:10px;font-family:Nunito;font-weight:700;font-size:18px;color:#7a5a3c">Ripe and ready! Harvest with the sickle.</div>
  <div class="bar" style="margin-top:10px"><i style="width:100%;background:linear-gradient(#ffd96b,#f0a529)"></i></div>
  <div style="margin-top:12px;display:flex;align-items:center;gap:10px;font-weight:600;font-size:22px"><span class="key">E</span>Harvest&nbsp;&nbsp;<span class="key" style="width:auto;padding:0 10px">Hold</span>Harvest row</div>
</div>
<div style="position:absolute;left:1010px;top:470px;width:0;height:0;border:14px solid transparent;border-right-color:#8a5a36;transform:translateX(-26px)"></div>
<div class="pill" style="left:28px;bottom:150px;font-size:22px;padding:8px 18px 8px 10px">{ic('wheat',34)}Wheat sells for <span style="color:#d08a1e">&nbsp;18</span>{ic('coin',28)}<span style="font-family:Nunito;font-size:17px;color:#6cb33f">&nbsp;▲ market day</span></div>
"""

# ---------------- SHOT 3: animals ----------------
def hearts(n, size=26):
    return "".join(ic('heart' if i<n else 'heart_o', size) for i in range(5))
s3 = top_bar("Summer", 12, "11:05 AM", "sun", "1,268", 61) + f"""
<div style="position:absolute;left:960px;top:440px;transform:translate(-50%,-100%)" class="panel">
  <div style="padding:10px 16px;display:flex;align-items:center;gap:8px">{ic('heart',38)}<span style="font-weight:700;font-size:26px">+5</span></div>
</div>
<div class="panel" style="left:1135px;top:455px;width:330px;padding:14px 18px">
  <div style="display:flex;justify-content:space-between;align-items:baseline"><span style="font-weight:700;font-size:30px">Daisy</span><span class="small">Cow · 2 yrs</span></div>
  <div style="display:flex;gap:4px;margin:6px 0 8px">{hearts(4,30)}</div>
  <div style="display:flex;align-items:center;gap:10px;font-family:Nunito;font-weight:700;font-size:18px;color:#7a5a3c">{ic('milk',32)} Milk ready · Mood: <span style="color:#6cb33f">Happy</span></div>
</div>
<div class="tag" style="left:604px;top:600px;font-size:20px">Cotton ♥♥♥</div>
<div class="tag" style="left:1630px;top:575px;font-size:20px">{''}3 eggs ready!</div>
<div class="panel" style="left:50%;bottom:30px;transform:translateX(-50%);width:1120px;height:210px;display:flex;gap:22px;padding:22px 26px">
  <div style="flex:none;width:150px;height:160px;border-radius:18px;background:linear-gradient(#ffe4b8,#ffd08a);border:3px solid #e2b26a;display:flex;align-items:flex-end;justify-content:center;overflow:hidden;position:relative">
     <svg width="130" height="150" viewBox="0 0 130 150"><ellipse cx="65" cy="160" rx="58" ry="50" fill="#f1f1ee"/><circle cx="65" cy="66" r="38" fill="#f5c9a0"/><path d="M27 66c0-30 16-44 38-44s38 14 38 44c-8-14-20-20-38-20s-30 6-38 20z" fill="#b5834c"/><circle cx="52" cy="72" r="4.5" fill="#4a3020"/><circle cx="78" cy="72" r="4.5" fill="#4a3020"/><path d="M56 88q9 7 18 0" stroke="#a0522d" stroke-width="3.5" fill="none" stroke-linecap="round"/><circle cx="44" cy="84" r="6" fill="#ff9e8a" opacity=".6"/><circle cx="86" cy="84" r="6" fill="#ff9e8a" opacity=".6"/></svg>
  </div>
  <div style="flex:1">
    <div style="display:inline-block;background:#8a5a36;color:#fff7e8;font-weight:700;font-size:24px;padding:2px 16px;border-radius:12px;margin-bottom:8px">Hana</div>
    <div style="font-family:Nunito;font-weight:700;font-size:27px;line-height:1.35;color:#5a3a22">Morning, neighbour! Daisy's been mooing for you since sunrise. Bring her some fresh hay and she'll give you her best milk today~</div>
    <div style="display:flex;gap:16px;margin-top:12px;justify-content:flex-end">
      <span class="btn">{ic('heart',30)} Pet Daisy</span><span class="btn alt">Ask about the festival</span>
    </div>
  </div>
</div>
"""

# ---------------- SHOT 4: evening ----------------
s4 = top_bar("Summer", 12, "7:50 PM", "moon", "1,268", 18, evening=True) + f"""
<div class="tag" style="left:1470px;top:790px;font-size:21px;background:#fff1c9">{''}<span class="key" style="width:30px;height:30px;font-size:18px;margin-right:6px">E</span>Go to bed</div>
<div class="panel" style="left:40px;top:205px;width:560px;padding:26px 30px 26px">
  <div style="position:absolute;left:50%;top:-30px;transform:translateX(-50%);background:#f0a529;border:4px solid #8a5a36;border-radius:20px;padding:6px 30px;font-weight:700;font-size:30px;color:#fff;box-shadow:0 5px 0 #6b4326;white-space:nowrap;text-shadow:0 2px 0 #b5571a">Day 12 Complete!</div>
  <div class="small" style="text-align:center;margin-top:14px">Shipping bin</div>
  <div style="margin-top:8px">
    <div class="task">{ic('wheat',40)}Golden Wheat ×38<span class="p">684 {''}</span></div>
    <div class="task">{ic('pumpkin',40)}Pumpkin ×6<span class="p">270</span></div>
    <div class="task">{ic('milk',40)}Fresh Milk ×2<span class="p">96</span></div>
    <div class="task">{ic('egg',40)}Egg ×5<span class="p">60</span></div>
    <div class="task">{ic('tomato',40)}Tomato ×9<span class="p">81</span></div>
  </div>
  <div style="display:flex;align-items:center;justify-content:space-between;margin-top:14px;padding:12px 18px;background:#ffefc4;border-radius:16px;border:3px solid #e8c56c">
    <span style="font-weight:700;font-size:28px">Total earned</span>
    <span style="display:flex;align-items:center;gap:8px;font-weight:700;font-size:36px;color:#c97a12">+1,191 {ic('coin',40)}</span>
  </div>
  <div style="display:flex;gap:18px;justify-content:center;margin-top:20px">
    <span class="btn">{ic('bed',34)} Sleep</span><span class="btn alt">Stay up a little</span>
  </div>
</div>
<div class="pill" style="right:30px;bottom:30px;font-size:22px;padding:8px 18px 8px 10px">{ic('cloud',34)}Tomorrow: light rain — crops water themselves!</div>
"""

SHOTS = [("01_morning_overview", "raw_01_overview.png", s1),
         ("02_wheat_harvest", "raw_02_harvest.png", s2),
         ("03_animal_pen", "raw_03_animals.png", s3),
         ("04_evening_day_end", "raw_04_evening.png", s4)]

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--allow-file-access-from-files"])
        pg = await b.new_page(viewport={"width":1920,"height":1080})
        for name, bg, body in SHOTS:
            f = HERE / f"{name}.html"; f.write_text(page(bg, body))
            await pg.goto(f.as_uri()); await pg.wait_for_timeout(400)
            await pg.screenshot(path=str(OUT / f"PocketAcres_{name}.png"))
        await b.close()
asyncio.run(main())
print("done")
