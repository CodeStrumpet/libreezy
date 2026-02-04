

#### Build Libreezy App from Command Line
`xcodebuild -workspace Libreezy.xcworkspace -scheme Libreezy -destination 'platform=macOS,arch=arm64' -configuration Release build`

`xcodebuild -workspace Libreezy.xcworkspace -scheme Libreezy -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=latest' -configuration Release build`
