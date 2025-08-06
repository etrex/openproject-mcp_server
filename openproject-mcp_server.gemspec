$:.push File.expand_path("../lib", __FILE__)
$:.push File.expand_path("../../lib", __dir__)

require "open_project/mcp_server/version"

# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name        = "openproject-mcp_server"
  s.version     = OpenProject::McpServer::VERSION

  s.authors     = "etrex"
  s.email       = "et284vu065k3@gmail.com"
  s.homepage    = "https://github.com/etrex/openproject-mcp_server"
  s.summary     = "OpenProject MCP (Model Context Protocol) Server"
  s.description = "A plugin that adds MCP server capabilities to OpenProject, allowing AI assistants to interact with OpenProject through the Model Context Protocol."
  s.license     = "GPL-3.0"


  s.files = Dir["{app,config,db,lib}/**/*"] + %w(CHANGELOG.md README.md)
end
