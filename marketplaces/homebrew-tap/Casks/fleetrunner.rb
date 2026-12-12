cask "fleetrunner" do
  version "2.3.0"
  sha256 "866591a3ad257f52a8100b9802d8c74d936fd9b0236ecfcc3cd901b455c0d17c"

  url "https://downloads.vohux.com/fleetrunner/FleetRunner-#{version}.dmg"
  name "FleetRunner"
  desc "Governed macOS background job scheduler with Touch ID approval and MCP server"
  homepage "https://vohux.com/fleetrunner"

  livecheck do
    url "https://downloads.vohux.com/fleetrunner/appcast.xml"
    strategy :sparkle
  end

  depends_on macos: ">= :sonoma"

  app "FleetRunner.app"
  binary "#{appdir}/FleetRunner.app/Contents/MacOS/fleetrunnerctl"

  zap trash: [
    "~/Library/Application Support/com.vohux.jobrunner",
    "~/Library/Logs/com.vohux.jobrunner",
  ]
end
