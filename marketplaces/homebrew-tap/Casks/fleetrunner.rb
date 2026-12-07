cask "fleetrunner" do
  version "1.0.0"
  sha256 "2a6a8512a22d15d999c406da469524aee2f2d1f4bfbe67aebda599c9cfd74ead"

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
