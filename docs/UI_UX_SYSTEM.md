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

Apply this theme to the active gameplay table.

- Use deep emerald velvet and warm brushed gold for the table and its trim.
- Preserve ornate **J, Q, K, A** court and ace artwork and **şəbəkə** card backs.
- Give randomized cultural props grounded contact shadows so they read as objects resting on the velvet.
- Use high-contrast **Pas** and **Götür** action pills with custom icons and visible labels. Preserve quick recognition and bottom reach during play.

Keep lobby and table palettes separate, including the overlays and controls belonging to each surface. Shared component behavior may be reused across themes. Resolve colors, materials, and icon treatments from the active theme. Inspect [lobby_theme.gd](../scripts/lobby_theme.gd) and [table_theme.gd](../scripts/table_theme.gd) for the existing Godot tokens before adding values.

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
