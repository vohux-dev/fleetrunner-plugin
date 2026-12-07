cask "fleetrunner" do
  version "0.1.3"
  sha256 "6e8f00d859af1a474b2e0e4b3862dca9804db34efb0514c0dae705170b762289"

  url "https://downloads.vohux.com/fleetrunner/FleetRunner-#{version}.dmg"
  name "FleetRunner"
  desc "Governed macOS background job scheduler with Touch ID approval and MCP server"
  homepage "https://vohux.com/fleetrunner"

  depends_on macos: ">= :ventura"

  app "FleetRunner.app"
  binary "#{appdir}/FleetRunner.app/Contents/MacOS/fleetrunnerctl"

  zap trash: [
    "~/Library/Application Support/com.vohux.jobrunner",
    "~/Library/Logs/com.vohux.jobrunner",
  ]
end
