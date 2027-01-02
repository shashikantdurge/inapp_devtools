A Flutter widget for rendering JSON as an expandable tree with syntax highlighting.

## Features

- Expand and collapse nested JSON objects and arrays.
- Syntax highlighting for keys, strings, numbers, booleans, and null values.
- Long-press context menu actions:
  - Copy value
  - Copy name
  - Copy property path
- Search with highlighted matches, also inside collapsed objects and arrays.
- Light and dark themes through `PrettyJsonTheme` ThemeExtension.

## Example

```dart
PrettyJson(
  encodedJson: '{"stringValue": "Hello, JSON tree!",emptyString": "","integerValue": 42, ... }',
  expanded: true,
  expandDepth: 1,
)
```
<p align="center">
  <img src="https://raw.githubusercontent.com/shashikantdurge/inapp_devtools/refs/heads/master/packages/flutter_pretty_json/assets/pretty_json_view.jpg" alt="Pretty JSON" height="400" />
  <img src="https://raw.githubusercontent.com/shashikantdurge/inapp_devtools/refs/heads/master/packages/flutter_pretty_json/assets/pretty_json_contextual_menu.jpg" alt="Contextual Menu Options" height="400" />
</p>


## Search

Pass the same `PrettyJsonSearchController` to `PrettyJson` and `PrettyJsonSearchBar`:

```dart
final searchController = PrettyJsonSearchController();

Column(
  children: [
    PrettyJsonSearchBar(controller: searchController),
    Expanded(
      child: PrettyJson(
        encodedJson: json,
        searchController: searchController,
      ),
    ),
  ],
)
```

To build your own controls, use `search`, `next`, `previous` and `clear` of the controller, and listen to it for `matchCount` and `currentMatch`. Change the highlight colors with `searchMatchColor` and `currentSearchMatchColor` of `PrettyJsonTheme`.

## Example app

A complete runnable sample is available in `example/lib/main.dart`.

## Contributing and support
- Open issues or feature requests in the repository issue tracker.
