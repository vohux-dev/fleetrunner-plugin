cask "fleetrunner" do
  version "2.2.0"
  sha256 "86cba4b316e1421fbb2a4ade62ed8e9ee823f7eb04eca4e8bb78a9b7d8d340ad"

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
