# Archived layouts

These layouts were removed from Globe Meet on 2026-12-12 so the app only uses the Focus layout.
They're kept here, outside the `MyApp` folder, so they aren't built into the app.

| File | What it is |
|---|---|
| `AppLayout.swift` | The `AppLayout` enum (list of layouts), the layout gallery, and its sketches |
| `CardsLayout.swift` | "Cards": step-by-step cards |
| `SplitLayout.swift` | "Side by Side": both cities next to each other with live clocks |
| `DashboardLayout.swift` | "Dashboard": tiles with clocks, difference, and day |
| `TimelineLayout.swift` | "Hour Strip": two 24-hour strips |

## Bringing them back

1. Move the files back into `MyApp/Views/Layouts/` (Xcode picks them up automatically).
2. In `ContentView.swift`, restore the layout choice. The last version that had it is the commit
   *before* "Keep only the Focus layout" — see `git log -- MyApp/ContentView.swift`. The pieces were:
   - `@AppStorage("globeMeet.layout") private var layout: AppLayout = .cards`
   - the `chooseLayout` onboarding step showing `LayoutGallery`
   - the toolbar "Layout" menu and the "Show All Layouts" sheet
   - `layout.view` in place of `FocusLayout()`

The components these layouts use (`PlaceButton`, `ConvertedTimeView`, `DurationPicker`,
`MeetingDetailsFields`, `ExtraPlacesRow`, `LiveClock`, …) are still in `MyApp/Views/Components.swift`.
