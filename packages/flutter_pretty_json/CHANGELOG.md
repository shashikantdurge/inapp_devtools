## 0.3.0
* Performance improvements
* Added search: pass a `PrettyJsonSearchController` to `PrettyJson`, and use it with the ready-made `PrettyJsonSearchBar` or your own controls.
* Added `searchMatchColor` and `currentSearchMatchColor` to `PrettyJsonTheme`.

## 0.2.0
* Added copyContentCallback parameter to PrettyJson widget to allow customizing the copy content behavior

## 0.1.2
* PrettyJson widget accepts optional params verticalDetails and horizontalDetails which includes ScrollController as well

## 0.1.1
* Added expand all and collapse all actions on Map & Array objects

## 0.1.0

* Initial release of `flutter_pretty_json`.
* Added `PrettyJson` widget to render JSON as an expandable tree view.
* Added syntax highlighting for keys, strings, numbers, booleans, and null values.
* Added long-press contextual actions: copy value, copy name, and copy property path.
* Added light and dark theme support via `PrettyJsonTheme` (`ThemeExtension`).
