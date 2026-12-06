use std::path::Path;
use zed_extension_api as zed;

struct FleetRunnerMcpExtension;

impl zed::Extension for FleetRunnerMcpExtension {
    fn new() -> Self {
        Self
    }

    fn context_server_command(
        &mut self,
        _context_server_id: &zed::ContextServerId,
        _project: &zed::Project,
    ) -> zed::Result<zed::Command> {
        let native = "/Applications/FleetRunner.app/Contents/MacOS/fleetrunnerctl";
        if Path::new(native).exists() {
            return Ok(zed::Command {
                command: native.to_string(),
                args: vec!["mcp".to_string()],
                env: vec![],
            });
        }
        Ok(zed::Command {
            command: "npx".to_string(),
            args: vec!["-y".to_string(), "@vohux/fleetrunner-mcp".to_string()],
            env: vec![],
        })
    }
}

zed::register_extension!(FleetRunnerMcpExtension);
