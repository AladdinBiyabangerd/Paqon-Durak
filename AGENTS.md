# Paqon Durak

Follow the [Godot run rule](.cursor/rules/latest-godot-preview.mdc) after each project change. Always finish with the latest version running in one visible game window managed by the agent.

Report milestone completion based on the delivery of its features. Track verification separately. Keep pending device, visual, and end-to-end checks out of milestone remainder lists.

## Mandatory UI/UX rules for Paqon Durak (`az.paqon.durak`)

Apply these rules to every UI feature, screen, revision, and new chat in this repository. Read the [UI/UX system](docs/UI_UX_SYSTEM.md) before designing or editing any interface.

- **Use game controls.** Plain text-only buttons, raw dropdowns, and dry list rows are prohibited. Every interactive button, selector pill, badge, filter, and card tile must combine a custom filled or duotone icon (20×20 to 28×28 px, aspect ratio preserved), a concise Azerbaijani label, a bevel, an inner highlight, a soft drop shadow, and 0.95× press-scale feedback. Use compact icon-paired headers or a brand badge. Oversized plain section headings at 28 px or above are prohibited.
- **Keep the themes separate.** Lobby, menus, and the in-game table HUD use Pearl Gray `#EEF1F6`, white `#FFFFFF` elevated cards/pills with a 16–20 px radius and 1 px `#DCE2EC` border, Royal Indigo `#4F46E5` to `#6366F1` for primary controls, and lavender `#EEF2FF` icon badges. `#0F172A` is gameplay text ink; `#F59E0B` is reserved for Fiş coins and ranks. The gameplay table follows the approved **Modern Baku Terrace** concept: bright sunset Baku/Caspian backdrop, light pearl-cream `#F7F4EE` to `#EDE8DE` table, champagne `#D6C29F` and warm wood trim, faint shebeke etching, and naturally shadowed cultural props. Retire the dark emerald velvet and heavy gold HUD. Preserve ornate J/Q/K/A artwork, Royal Indigo and champagne geometric card backs, and icon-and-label Pas / Götür pills. Keep palette tokens and themed surfaces within their own theme.
- **Reuse components first.** Before creating a screen, check `res://scenes/ui/components/` for `GameActionButton`, `IconChoicePill`, `ChipBadge`, `AvatarFrame`, `RoomListCard`, and `ModalShell`. Reuse existing implementations. When a needed component is missing, establish it as a shared component before using it in a screen. Keep native Godot buttons and option controls behind the shared component interface.
- **Design for portrait and Azerbaijani.** Support 9:20 phones through 3:4 tablets, respect top and bottom safe areas, and keep frequent actions within thumb reach. Verify fonts and layouts with `ə, ı, İ, ö, ü, ş, ç, ğ`.
- **Verify the rendered result.** Use the `ui-craft` skill for visual work. Find theme tokens before adding values, check contrast, and render and inspect both endpoint aspect ratios before reporting visual completion. Name any verification that is still pending.
- **Deliver small playable slices.** At milestone completion or when chat context grows heavy, stop at a clean build, summarize delivery and verification separately, and ask the user to open a fresh chat for the next slice.
