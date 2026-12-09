cask "fleetrunner" do
  version "2.0.0"
  sha256 "6103ae23facff3744d08b00b97078eef173bd84f9731de526514a2faeb9087e2"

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
