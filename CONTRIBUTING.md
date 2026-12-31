# Contributing

## Development

Run the macOS test suite from the repository root:

```sh
swift test
```

Build the examples independently:

```sh
swift build --package-path Examples/CodableRoutes
swift build --package-path Examples/RoutingCenter
```

Time the routing and coding hot paths in release mode. The run fails when a guarded path regresses, and CI runs it on Linux:

```sh
make benchmark
```

The repository's `Makefile` also provides formatting, linting, and platform-specific test targets. CI runs the checks of `make lint` on every pull request, with the SwiftFormat and SwiftLint versions pinned in `Mintfile` and the actionlint version pinned in the workflow. Development tool versions are managed through Mint and Homebrew files in the repository.

## Documentation

The guides are Markdown files in [Documentation/Site](Documentation/Site). The [central documentation repository](https://github.com/modern-swift-dev/docs) builds them and the API reference into the website. Its README explains how guides are organized and how to preview them. A change appears on the website after the next release of this package. Commit documentation sources only.

Run `make check-documentation-examples` after changing a page or the public API. It compiles every Swift sample of the README, the guides, and any DocC catalog against the current source, and CI runs it too. The samples of a page form one program, so a sample can use what the page showed before it. Put `<!-- separate example -->` above a sample that starts over, and `<!-- not compiled: reason -->` above one that is not code to run. Samples with the title `Package.swift` are skipped. CI runs on Linux, which has no SwiftUI, so run the check on macOS after changing the SwiftUI guide.
