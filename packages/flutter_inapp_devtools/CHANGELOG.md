## 0.3.0
* Support for filters in Network tool UI with built-in content type filters.
* Search in request and response bodies in Network tool.
* Search the request list by URI.
* Added `DataPreviewExtension.createSearch` to make custom previews searchable.
* The panel stays above the on-screen keyboard.
* Breaking change: renaming networkRequestFilters to initialFilters in NetworkTool constructor.

## 0.2.0
* Long press on analytics events or logs or network headers to copy the data.
* Added a param - copyDataCallback. Customise the copy data functionality.

## 0.1.3
* Fixed analysis warnings
* Updated README.md

## 0.1.2
* Added ensureInitialized method to Built in Tools

## 0.1.1
* Updated readme.md

## 0.1.0
* A tool to monitor all network requests, analytics events, and debugging logs in real-time, directly inside your app.
* Any request made through HttpClient is automatically recorded and displayed in the NetworkTool.
* Logging is automatically recorded and displayed in the LoggingTool. For this you need to use the Logger package.
