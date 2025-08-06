class ApplicationTool
  # Base class for all MCP tools in this plugin
  # Provides common functionality for OpenProject integration
  
  def initialize
    # Initialize any common setup here
  end
  
  def call(**args)
    # This method should be overridden in subclasses
    raise NotImplementedError, "Subclasses must implement #call method"
  end
  
  protected
  
  def current_user
    # For MCP tools, we use the first admin user as a system user
    # In production, you might want to create a dedicated MCP user
    User.admin.active.first || User.active.first
  end
  
  def format_work_package(work_package)
    {
      id: work_package.id,
      subject: work_package.subject,
      description: work_package.description&.truncate(200),
      status: work_package.status.name,
      project: work_package.project.name,
      type: work_package.type.name,
      author: work_package.author.name,
      created_at: work_package.created_at.iso8601,
      updated_at: work_package.updated_at.iso8601
    }
  end
  
  def format_project(project)
    {
      id: project.id,
      name: project.name,
      identifier: project.identifier,
      description: project.description&.truncate(200),
      status: project.active? ? "active" : "inactive",
      created_at: project.created_at.iso8601,
      updated_at: project.updated_at.iso8601
    }
  end
end