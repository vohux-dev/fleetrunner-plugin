cask "fleetrunner" do
  version "2.1.0"
  sha256 "0124ea6bc6ce94511d6cc03a24bccd9d4f87a4ff818968ab42875bc2b0aa2261"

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
