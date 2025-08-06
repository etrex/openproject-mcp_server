# Prevent load-order problems in case openproject-plugins is listed after a plugin in the Gemfile
# or not at all
require "open_project/plugins"

module OpenProject::McpServer
  class Engine < ::Rails::Engine
    engine_name :openproject_mcp_server

    include OpenProject::Plugins::ActsAsOpEngine

    register "openproject-mcp_server",
             :author_url => "https://github.com/etrex/openproject-mcp_server",
             :requires_openproject => ">= 6.0.0"

    config.autoload_paths += %W(#{config.root}/app/tools)
    
    initializer 'openproject_mcp_server.register_hooks' do
      # Add any initialization hooks here if needed
    end
    
    # Register routes
    config.after_initialize do
      Rails.application.routes.prepend do
        match '/mcp', to: 'mcp_server#handle', via: [:get, :post]
      end
    end

  end
end
