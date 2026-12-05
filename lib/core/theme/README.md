# Theme rule (whole team)

Colours, text styles and spacing come **only** from the theme. The spec checks this
(Requirement #1: "no hard-coded colours or text styles inside widgets").

Inside widgets, never write:

- `Color(...)` or `Colors.x`
- `TextStyle(...)`
- magic numbers for padding and gaps (`EdgeInsets.all(16)`, `SizedBox(height: 12)`)

Use instead:

| Need | Use |
|------|-----|
| A colour | `Theme.of(context).colorScheme.primary` (`onSurface`, `error`, `surfaceContainer`, ...) |
| A text style | `Theme.of(context).textTheme.titleMedium` (`bodyLarge`, `labelSmall`, ...) |
| Padding / gaps | `context.spacing.md` (`xs` 4, `sm` 8, `md` 16, `lg` 24, `xl` 32) |

```dart
// ✗ wrong
Text('Score', style: TextStyle(fontSize: 18, color: Colors.orange));
Padding(padding: EdgeInsets.all(16), child: ...);

// ✓ right
Text('Score', style: Theme.of(context).textTheme.titleMedium);
Padding(padding: EdgeInsets.all(context.spacing.md), child: ...);
```

To change a style slightly, start from the theme one:

```dart
final text = Theme.of(context).textTheme;
Text('42', style: text.displaySmall?.copyWith(color: Theme.of(context).colorScheme.primary));
```

Buttons, cards, text fields, app bars and snack bars are already styled in
`app_theme.dart`, so use the plain widgets (`FilledButton`, `Card`, `TextField`, ...)
without a `style:`.

`context.spacing` needs `import 'package:quiz_arena/core/theme/spacing.dart';`.
