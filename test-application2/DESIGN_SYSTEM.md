# BreakdownBuddy — UI Design System

Centralized visual tokens and reusable Material 3 components in `Source-Code/lib/core/`.

## Tokens (`lib/core/theme/app_tokens.dart`)

- **Palette:** High-contrast amber primary (`#B45309` light / `#F59E0B` dark), slate secondary (`#0F172A`), emergency red (`#B91C1C`), success green (`#15803D`), warning amber (`#A16207`), info blue (`#1D4ED8`).
- **Spacing:** `spaceXs=4`, `spaceSm=8`, `spaceMd=16`, `spaceLg=24`, `spaceXl=32`.
- **Radii:** `radiusSm=8`, `radiusMd=12`, `radiusLg=16`, `radiusPill=999`.
- **Touch targets:** `minTouchTarget=48` logical pixels.

## Themes (`lib/core/theme/app_theme.dart`)

- `AppTheme.light()` and `AppTheme.dark()` (both Material 3, honoring `ThemeMode.system`).

## Shared Components (`lib/core/widgets/`)

- `AppButton` — `primary`, `secondary`, `danger`, and `text` variants with `isLoading`, disabled state, icon, and `Semantics`.
- `AppCard` — bordered rounded surface card with optional `onTap` and `semanticLabel`.
- `AppTextField` — labeled `TextFormField` inheriting theme borders and error styling.
- `StatusBadge` — tone-aware pill (`neutral`, `info`, `success`, `warning`, `danger`).
- `LoadingStateView`, `EmptyStateView`, `ErrorStateView` — consistent feedback states.
