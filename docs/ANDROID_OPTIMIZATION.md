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
