# Android export checks after AAB 18

Godot 4.7.2 stable, Android Play release. Source art stays lossless and versioned.
The numbers below are compressed imported entries in bytes. Zero means excluded.
Inspection used Godot texture readback, plus the terrace scene at 360×800 and
600×800. These are desktop renders. Android GPU quality still needs confirmation.

|Asset|Before|After|Inspection|
|---|---:|---:|---|
| assets/baku-terrace.jpg | 0 | 0 | Excluded, unchanged skyline |
| assets/craft/players.png | 0 | 0 | Excluded, unchanged faces |
| assets/craft/terrace.png | 538609 | 538609 | VRAM texture retained, sunset intact |
| assets/lobby/champion.png | 532492 | 251660 | Crown and transparent rim intact |
| assets/lobby/courtyard.png | 410162 | 132223 | Logo and faces remain distinct |
| assets/lobby/cup.png | 464238 | 136537 | Engraving visible |
| assets/lobby/illustrations.png | 1700339 | 471241 | 990², scaled atlas edges, no visible bleed |
| assets/lobby/room.png | 1914820 | 397502 | 1536×614, table detail retained |
| assets/lobby/tea.png | 1624398 | 276103 | 1620×540, glass and chips distinct |
| assets/styles/back_goygol.png | 425487 | 157950 | Compass readable |
| assets/styles/back_seki.png | 446434 | 150174 | Lattice remains distinct |
| assets/styles/back_venesiya.png | 413254 | 140157 | Mask edges intact |
| assets/styles/scene_goygol.png | 552639 | 552639 | VRAM retained, lake reflection intact |
| assets/styles/scene_istanbul.png | 496043 | 496043 | VRAM retained, city lights intact |
| assets/styles/scene_seki.png | 502079 | 502079 | VRAM retained, brickwork intact |
| assets/styles/scene_venesiya.png | 470321 | 470321 | VRAM retained, canal intact |
| assets/NotoSans.ttf | 1355359 | 551624 | AZ/EN/RU/TR checks passed |

Room and tea are cover images in TableLobbyStyle.scene. The observed lobby
body is 400 or 480 logical units wide, plus two 16-unit margins. The banner
height ranges from a navigation strip to 176 units or expands in practice.
TerraceArt tiles display up to 176 logical units. The nine adjusted imports use
lossy quality 0.96 without mipmaps. Preserve the five already VRAM-compressed
full-screen scenes and original card-back dimensions.

## Font check

Run with fontTools in a temporary environment. The original font is in Git.
The original also relies on fallback for →♠♣♥♦. Keep system fallback enabled.

```sh
git show d5cae2b:assets/NotoSans.ttf > /tmp/paqon-original.ttf
python3 tools/check_font.py /tmp/paqon-original.ttf assets/NotoSans.ttf
```

Printable character inventory from locale columns, scripts and required alphabets

     !"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_abcdefghijklmnopqrstuvwxyz{|}~«·»ÇÖ×ÜâçöüĞğİıŞşƏəЁАБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдежзийклмнопрстуфхцчшщъыьэюяё–—’…№→−♠♣♥♦

## Candidate 19 results

Android Play, 0.0.0.10, code 19 in an isolated export copy. The developer's
local presets remain intact. The signed archive uses the same certificate as
18. Do not publish or merge before testing the minified plugins on ANY-LX1.

|Bytes|18|19|
|---|---:|---:|
|AAB|87706930|86763011|
|ARM64 download estimate|61211202|48031555|
|ARM32 download estimate|62642361|49462735|
|Compressed DEX|11182032|4628385|
|Install-time pack|24268565|17649714|

bundletool 1.18.3, SDK 34, 420 dpi, az, one ABI per device. These are full
download estimates, not delta updates or installed sizes. Each ABI needs
the engine and native dependencies for that architecture. Retain both to
avoid excluding 32-bit devices. Play delivers the applicable ABI split.

R8 produces mapping.txt and BUNDLE-METADATA/com.android.tools.build.obfuscation/proguard.map.
For future releases place the official [4.7.2 template archive](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)
in ~/.gradle/paqon/Godot_native_debug_symbols.4.7.2.stable.template_release.android.zip
or set PAQON_GODOT_SYMBOLS to the ZIP path. Requires Python 3 and NDK LLVM.
Keep the pinned checksum and both Build IDs in sync when upgrading Godot.
SYMBOL_TABLE keeps native function names without full source-level DWARF.
The signed bundle contains real .so.sym entries under
BUNDLE-METADATA/com.android.tools.build.debugsymbols, separate from device downloads.
Verify the bundle in Play Console per version. Third-party stripped libraries
may still trigger warnings. Never reuse symbols from a different Build ID.

## Client behavior and verification

- Previous Android inbox bridge checked every 400 ms, invite bridge every
  500 ms. Both now drain on events, identity setup and resume. Registration
  retries keep their own backoff. The tournament scheduler remains separate.
- Foreground refresh backs off from 60 to 120, 240 and 300 seconds. Hidden or
  suspended views do not start syncs. Manual refresh and receipt actions
  bypass the delay. GET /inbox supports 304. Older servers fall back to the
  previous community POST on 404 or 405. Opening and acknowledging stay POST.
- PostgreSQL and Godot tested gifts, account reset, badges, unchanged row
  identity, selective replacement, invites and tournament play. See AppBackend
  docs/paqon-load-19.md for the paired HTTP load test.
- ANY-LX1 was absent. Startup, FPS, jank, GPU memory, PSS, RSS, thermals,
  battery, crashes and ANRs remain unmeasured. Run tools/profile_android.sh
  on each installed version. Also verify sign-in, FCM foreground and cold
  opens, rewarded ads, Play Billing product queries and Play updates.

## Store wording review

Keep the existing assets/mətn.csv strings unchanged pending a separate decision.

|Line|AZ|EN|RU|TR|
|---|---|---|---|---|
|186|Bütün mərc pillələri|All stakes|Все ставки|Tüm bahisler|
|337|Mərci azalt|Lower stake|Уменьшить ставку|Bahsi azalt|
|338|Mərci artır|Raise stake|Повысить ставку|Bahsi artır|

README.md line 102 also mentions filtering by stake. Line 93 says chips
cannot be cashed out. The four default Play listing translations reviewed
state chips cannot be exchanged for real money. Clarify that players cannot
transfer chips directly to one another. Review simulated gambling restrictions
for Algeria, Iran, Libya, Qatar, Syria and Yemen in Policy status. Appeal only
with accurate evidence. No store, distribution or game rule edits were made.
