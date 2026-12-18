#!/bin/sh

# macOS System Defaults Configuration
# This script applies macOS system settings for improved developer experience.
# run_onchange_: an edit here re-runs it on every Mac at the next apply.

set -e

case "$(uname -s)" in
  Darwin*)
    echo "Applying macOS system defaults..."
    
    # Show hidden files in Finder
    defaults write com.apple.finder AppleShowAllFiles -bool true
    
    # Show all file extensions
    defaults write NSGlobalDomain AppleShowAllExtensions -bool true
    
    # Gatekeeper's "downloaded from the internet" check stays on. An earlier
    # version of this script wrote LSQuarantine=false; remove it where it was
    # written. The key is absent on a new machine, so a failure is expected.
    defaults delete com.apple.LaunchServices LSQuarantine 2>/dev/null || true
    
    # Enable fast key repeat
    defaults write NSGlobalDomain KeyRepeat -int 2
    defaults write NSGlobalDomain InitialKeyRepeat -int 15
    
    # Expand save panel by default
    defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true
    defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode2 -bool true
    
    # Expand print panel by default
    defaults write NSGlobalDomain PMPrintingExpandedStateForPrint -bool true
    defaults write NSGlobalDomain PMPrintingExpandedStateForPrint2 -bool true
    
    # Save to disk (not to iCloud) by default
    defaults write NSGlobalDomain NSDocumentSaveNewDocumentsToCloud -bool false
    
    # Disable automatic period substitution
    defaults write NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false
    
    # Disable smart quotes
    defaults write NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false
    
    # Disable smart dashes
    defaults write NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
    
    # Show path bar in Finder
    defaults write com.apple.finder ShowPathbar -bool true
    
    # Show status bar in Finder
    defaults write com.apple.finder ShowStatusBar -bool true
    
    # Use list view by default in Finder
    defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"
    
    # Avoid creating .DS_Store files on network or USB volumes
    defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
    defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true
    
    # Show the ~/Library folder
    chflags nohidden ~/Library
    
    # Disable the sound effects on boot
    sudo nvram SystemAudioVolume=" " || true
    
    # Enable tap to click on trackpad
    defaults write com.apple.AppleMultitouchTrackpad Clicking -bool true
    defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
    defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1

    # Dock: set icon size and magnification
    defaults write com.apple.dock tilesize -int 43
    defaults write com.apple.dock magnification -bool true
    defaults write com.apple.dock largesize -int 72

    # Enable full keyboard access for all controls (e.g. enable Tab in modal dialogs)
    defaults write NSGlobalDomain AppleKeyboardUIMode -int 3

    # Enable Spotlight clipboard history (Results from Clipboard)
    defaults write com.apple.Spotlight PasteboardHistoryEnabled -bool true
    
    # Restart affected applications
    echo "Restarting Finder to apply changes..."
    killall Finder || true
    killall Dock || true
    
    echo "macOS defaults applied successfully!"
    echo "Note: Some changes may require a logout/restart to take full effect."
    ;;
  *)
    echo "Not macOS - skipping macOS defaults"
    ;;
esac
