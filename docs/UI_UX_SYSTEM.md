# Paqon Durak UI/UX system

These requirements apply project-wide to Paqon Durak (`az.paqon.durak`) in Godot 4. The root [AGENTS.md](../AGENTS.md) is the entry point for every UI task.

## Game controls and hierarchy

Plain text-only buttons, raw dropdowns, and unstyled list rows are prohibited. Every interactive button, selector pill, badge, filter, and card tile requires all of the following.

- A custom filled or duotone icon in a 20×20 to 28×28 px box. Preserve the source aspect ratio. Reserve layout space for the icon so it stays clear of the label at narrow widths.
- A concise Azerbaijani action or value label. Keep the label visible alongside the icon. Expose an accessible name that identifies the action or value.
- A bevel, an inner highlight, and a soft drop shadow that establish the control's depth. Give default, selected, focused, pressed, and disabled states distinct visual treatments where applicable.
- On press, scale the visual surface to **0.95×** around its center. Restore it on release or cancellation. Keep the layout and interactive hit area stable during feedback.

Use compact section headers with a small themed icon or suit badge. Use a brand badge where branding belongs. Plain section headings at **28 px or above** are prohibited. Keep secondary information subordinate to the section title and its primary action.

## Theme boundaries

### Pearl Gray & Royal Indigo

Apply this theme to the lobby and menus.

- Use **Pearl Gray `#EEF1F6`** for the background.
- Use **white `#FFFFFF`** for cards and containers, with a **16–20 px radius**, a **1 px `#DCE2EC` border**, and a soft elevation shadow.
- Use **Royal Indigo `#4F46E5` → `#6366F1`** for active selector pills, primary calls to action, and the active bottom tab.
- Use **soft lavender `#EEF2FF`** for circular or pill-shaped icon badges.
- Reserve **gold `#F59E0B`** for **Fiş** and ranks. Use indigo or other lobby theme tokens for general navigation and decorative emblems.

### Məxmər çayxana

The approved gameplay standard is **Modern Baku Terrace + Royal Indigo HUD**. The prior dark emerald velvet table and heavy gold HUD are retired.

- Use a real panoramic photograph of Baku Boulevard, the Caspian waterfront and the Flame Towers hillside. Keep the shoreline promenade, bay, and recognizable towers together in the view. The bundled crop is credited in `assets/BAKU_TERRACE_CREDIT.md`. Place the light pearl-cream table (`#F7F4EE` to `#EDE8DE`) in front; frame it with warm wood and brushed champagne `#D6C29F`, with faint geometric shebeke etching.
- Use pearl/white HUD cards and pills (`#EEF1F6`, `#FFFFFF`) with `#DCE2EC` borders, soft shadows and compact rounded corners. Primary controls use Royal Indigo `#4F46E5` to `#6366F1`; icon badges use `#EEF2FF`; gameplay text uses slate ink `#0F172A`. Gold `#F59E0B` is reserved for Fiş coins and ranks.
- Keep the top bar icon-led: exit, sound and rules buttons; a coin and match-mode pill; a compact sword/shield phase icon; an indigo stock count and a framed Bito zone. Opponent seats use white/indigo avatar frames with card-count and hourglass chips. The bottom bar keeps the Fiş chip left, tactile indigo **Götür** and **Pas** action pills within thumb reach, and chat/emoji on the right.
- Preserve ornate **J, Q, K, A** court and ace artwork and Royal Indigo/champagne geometric **şəbəkə** card backs. Randomized armudu, təsbeh, baklava and dice props need soft contact shadows suited to sunset light.
- Keep controls on the shared component interface: `GameActionButton`, `IconChoicePill`, `ChipBadge`, `AvatarFrame`, and `ModalShell`. Use compact custom icons, Azerbaijani labels, bevel/highlight/shadow depth, accessible names, and 0.95× press feedback.

Keep the lobby and gameplay surfaces distinct while applying the pearl/indigo control language to both. Resolve colors, materials, and icon treatments from the shared tokens in [lobby_theme.gd](../scripts/lobby_theme.gd) and [table_theme.gd](../scripts/table_theme.gd).

## Shared Godot components

Check `res://scenes/ui/components/` and existing implementations before creating any screen. Reuse the standard component that fits. If it is missing, extract the applicable existing behavior or implement the shared component in that directory as part of the slice that needs it. Expose state, localized labels, and signals through the component. Native `Button` or `OptionButton` nodes may supply internal Godot semantics when wrapped by the appropriate game component.

- **GameActionButton** pairs a custom action icon with an Azerbaijani verb. It owns tactile feedback, interactive states, and the activation signal.
- **IconChoicePill** presents a single choice with an icon, label, selection state, and explicit locked or disabled treatment. Use it for selectors and filters.
- **ChipBadge** pairs the custom Fiş coin artwork with a formatted numeric value. An interactive wager variant follows the full control and press rules.
- **AvatarFrame** presents a framed identity image or a themed fallback. If actionable, it includes a visible Azerbaijani label and follows the full control rules.
- **RoomListCard** groups host identity, stake, occupied and available seats, card count, and an icon-and-label join action. Label examples and keep their join action disabled.
- **ModalShell** provides a themed surface, compact icon-paired heading, and shared game actions. Keep content scrollable when it exceeds the available safe area and preserve keyboard and controller focus navigation.

## Portrait layout and typography

- Build for portrait layouts spanning narrow **9:20 phones** to **3:4 tablets**. Respect top and bottom safe areas around cutouts and system gestures.
- Keep frequent actions in the bottom thumb-reach zone. Give them stable touch targets and enough separation to tap accurately. Allow longer content to scroll without obscuring persistent actions.
- Check that the font, weight, and fallbacks render **ə, ı, İ, ö, ü, ş, ç, ğ** crisply. Test labels at actual on-screen size using real Azerbaijani strings, including long values, uppercase codes, and disabled-state explanations.

## Verification and handoff

Work in small, playable vertical slices. Use the `ui-craft` workflow to locate tokens, measure contrast, and inspect rendered screenshots at both target aspect ratios. Include safe-area checks and exercise the relevant control states. Follow the [Godot run rule](../.cursor/rules/latest-godot-preview.mdc) and leave the latest build visible in one agent-managed game window.

When the milestone is delivered or chat context grows heavy, stop at a clean build. Summarize the features shipped and report verification separately, including any checks still pending. Ask the user to open a fresh chat for the next slice.
