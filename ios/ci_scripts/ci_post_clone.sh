#!/bin/sh

# Xcode Cloud post-clone script for Flutter iOS builds
# This script runs after the repository is cloned in Xcode Cloud

set -e

echo "=== Flutter CI Post Clone Script ==="

# Navigate to project root
cd "$CI_PRIMARY_REPOSITORY_PATH"

# Install Flutter SDK
echo "Installing Flutter..."
git clone https://github.com/flutter/flutter.git --depth 1 -b stable "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

# Verify Flutter installation
flutter --version

# Precache iOS artifacts (required before pod install)
echo "Precaching iOS artifacts..."
flutter precache --ios

# Get Flutter dependencies
echo "Running flutter pub get..."
flutter pub get

# Install CocoaPods dependencies
echo "Running pod install..."
cd ios
pod install --repo-update

echo "=== CI Post Clone Complete ==="
