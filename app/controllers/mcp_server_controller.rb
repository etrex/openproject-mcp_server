class McpServerController < ApplicationController
  skip_before_action :verify_authenticity_token
  skip_before_action :authorization_check_required
  
  # 跳過登入要求
  def require_login
    # MCP endpoint 不需要登入
  end
  
  no_authorization_required! :handle
  
  def handle
    Rails.logger.info "MCP Server: Request received! Method: #{request.method}, Remote IP: #{request.remote_ip}"
    
    case request.method
    when 'POST'
      handle_mcp_request
    when 'GET'
      render json: {
        message: "OpenProject MCP Server is running",
        version: OpenProject::McpServer::VERSION,
        transport: "Streamable HTTP",
        available_tools: ["projects", "work_packages", "get_work_package", "edit_work_package", "create_work_package", "delete_work_package", "list_assignable_users"]
      }
    else
      head :method_not_allowed
    end
  end

  private

  def handle_mcp_request
    begin
      # 解析 JSON-RPC 請求
      request_body = request.body.read
      Rails.logger.info "MCP Request body: #{request_body}"
      mcp_request = JSON.parse(request_body)
      
      case mcp_request['method']
      when 'initialize'
        render json: initialize_response(mcp_request['id'])
      when 'tools/list'
        render json: tools_list_response(mcp_request['id'])
      when 'tools/call'
        render json: tools_call_response(mcp_request['id'], mcp_request['params'])
      when 'ping'
        render json: ping_response(mcp_request['id'])
      when 'notifications/initialized'
        # OpenAI MCP sends this notification after initialization
        # Notifications don't require a response, but we'll send an empty one
        head :no_content
      else
        render json: error_response(mcp_request['id'], -32601, "Method not found")
      end
    rescue JSON::ParserError
      render json: error_response(nil, -32700, "Parse error")
    rescue => e
      Rails.logger.error "MCP Server Error: #{e.message}\n#{e.backtrace.join("\n")}"
      render json: error_response(nil, -32603, "Internal error: #{e.message}")
    end
  end

  def initialize_response(id)
    {
      jsonrpc: "2.0",
      id: id,
      result: {
        protocolVersion: "2025-06-18",
        capabilities: {
          tools: {},
          resources: {}
        },
        serverInfo: {
          name: "openproject-mcp-server",
          version: OpenProject::McpServer::VERSION
        }
      }
    }
  end

  def tools_list_response(id)
    tools = [
      {
        name: "list_projects",
        description: "取得 OpenProject 專案列表",
        inputSchema: {
          type: "object",
          properties: {
            limit: { 
              type: "integer", 
              description: "限制回傳的專案數量",
              default: 20,
              maximum: 100
            }
          }
        }
      },
      {
        name: "list_work_packages",
        description: "取得指定專案的工作項目列表", 
        inputSchema: {
          type: "object",
          properties: {
            project_id: { 
              type: "integer", 
              description: "專案 ID"
            },
            limit: { 
              type: "integer", 
              description: "限制回傳的工作項目數量",
              default: 20,
              maximum: 100
            }
          },
          required: ["project_id"]
        }
      },
      {
        name: "get_work_package",
        description: "取得單一工作項目的完整詳細資訊",
        inputSchema: {
          type: "object",
          properties: {
            work_package_id: {
              type: "integer",
              description: "工作項目 ID"
            }
          },
          required: ["work_package_id"]
        }
      },
      {
        name: "edit_work_package",
        description: "編輯工作項目的各種屬性。所有欄位都是可選的，僅更新提供的欄位。",
        inputSchema: {
          type: "object",
          properties: {
            work_package_id: {
              type: "integer",
              description: "要編輯的工作項目 ID"
            },
            subject: {
              type: "string",
              description: "工作項目標題"
            },
            description: {
              type: "string",
              description: "工作項目描述"
            },
            status_id: {
              type: "integer",
              description: "狀態 ID (1:New, 2:In specification, 3:Specified, 4:Confirmed, 5:To be scheduled, 6:Scheduled, 7:In progress, 8:Developed, 9:In testing, 10:Tested, 11:Test failed, 12:Closed, 13:On hold, 14:Rejected)"
            },
            type_id: {
              type: "integer", 
              description: "類型 ID (1:Task, 2:Milestone, 3:Phase, 4:Feature, 5:Epic, 6:User story, 7:Bug, 8:All CFS, 9:Required CF)"
            },
            priority_id: {
              type: "integer",
              description: "優先級 ID (7:Low, 8:Normal, 9:High, 10:Immediate)"
            },
            assigned_to_id: {
              type: "integer",
              description: "負責人 ID (設為 0 表示取消指派)"
            },
            responsible_id: {
              type: "integer", 
              description: "責任人 ID (設為 0 表示取消指派)"
            },
            category_id: {
              type: "integer",
              description: "分類 ID (設為 0 表示清除)"
            },
            version_id: {
              type: "integer",
              description: "版本 ID (設為 0 表示清除)"
            },
            start_date: {
              type: "string",
              description: "開始日期 (YYYY-MM-DD 格式)"
            },
            due_date: {
              type: "string", 
              description: "到期日期 (YYYY-MM-DD 格式)"
            },
            estimated_hours: {
              type: "number",
              description: "預估工時 (小時)"
            },
            remaining_hours: {
              type: "number",
              description: "剩餘工時 (小時)"
            },
            done_ratio: {
              type: "integer",
              description: "完成度 (0-100)"
            },
            story_points: {
              type: "integer", 
              description: "故事點數"
            },
            parent_id: {
              type: "integer",
              description: "父工作項目 ID (設為 0 表示清除)"
            }
          },
          required: ["work_package_id"]
        }
      },
      {
        name: "create_work_package",
        description: "在指定專案中建立新的工作項目。需要專案 ID 和標題，其他欄位都是可選的。",
        inputSchema: {
          type: "object",
          properties: {
            project_id: {
              type: "integer",
              description: "專案 ID（必填）"
            },
            subject: {
              type: "string",
              description: "工作項目標題（必填）"
            },
            description: {
              type: "string",
              description: "工作項目描述"
            },
            type_id: {
              type: "integer",
              description: "類型 ID (依專案而定)"
            },
            status_id: {
              type: "integer",
              description: "狀態 ID (1:New, 2:In specification, 3:Specified, 4:Confirmed, 5:To be scheduled, 6:Scheduled, 7:In progress, 8:Developed, 9:In testing, 10:Tested, 11:Test failed, 12:Closed, 13:On hold, 14:Rejected)"
            },
            priority_id: {
              type: "integer",
              description: "優先級 ID (7:Low, 8:Normal, 9:High, 10:Immediate)"
            },
            assigned_to_id: {
              type: "integer",
              description: "負責人 ID"
            },
            responsible_id: {
              type: "integer",
              description: "責任人 ID"
            },
            category_id: {
              type: "integer",
              description: "分類 ID (依專案而定)"
            },
            version_id: {
              type: "integer",
              description: "版本 ID (依專案而定)"
            },
            start_date: {
              type: "string",
              description: "開始日期 (YYYY-MM-DD 格式)"
            },
            due_date: {
              type: "string",
              description: "到期日期 (YYYY-MM-DD 格式)"
            },
            estimated_hours: {
              type: "number",
              description: "預估工時 (小時)"
            },
            done_ratio: {
              type: "integer",
              description: "完成度 (0-100)"
            },
            story_points: {
              type: "integer",
              description: "故事點數"
            },
            parent_id: {
              type: "integer",
              description: "父工作項目 ID"
            }
          },
          required: ["project_id", "subject"]
        }
      },
      {
        name: "delete_work_package", 
        description: "刪除指定的工作項目。如果有相關聯的資料（如時間記錄），需要使用 force 參數強制刪除。",
        inputSchema: {
          type: "object",
          properties: {
            work_package_id: {
              type: "integer",
              description: "要刪除的工作項目 ID"
            },
            force: {
              type: "boolean",
              description: "是否強制刪除（將同時刪除相關的時間記錄和關聯）",
              default: false
            }
          },
          required: ["work_package_id"]
        }
      },
      {
        name: "list_assignable_users",
        description: "取得可以被分派任務的使用者列表。可依專案篩選，或取得全域可用使用者。",
        inputSchema: {
          type: "object",
          properties: {
            project_id: {
              type: "integer",
              description: "專案 ID（可選，不提供則取得全域可分派使用者）"
            },
            include_groups: {
              type: "boolean",
              description: "是否包含群組（目前尚未實作）",
              default: false
            },
            role_filter: {
              type: "string",
              description: "角色篩選（可選，如 'Project admin', 'Member', 'admin' 等）"
            },
            limit: {
              type: "integer",
              description: "限制回傳的使用者數量",
              default: 50,
              maximum: 200
            }
          }
        }
      }
    ]
    
    {
      jsonrpc: "2.0",
      id: id,
      result: { tools: tools }
    }
  end

  def tools_call_response(id, params)
    tool_name = params['name']
    arguments = params['arguments'] || {}
    
    result = case tool_name
    when 'list_projects'
      ProjectsTool.new.call(**arguments.deep_symbolize_keys)
    when 'list_work_packages'
      WorkPackagesTool.new.call(**arguments.deep_symbolize_keys)
    when 'get_work_package'
      GetWorkPackageTool.new.call(**arguments.deep_symbolize_keys)
    when 'edit_work_package'
      EditWorkPackageTool.new.call(**arguments.deep_symbolize_keys)
    when 'create_work_package'
      CreateWorkPackageTool.new.call(**arguments.deep_symbolize_keys)
    when 'delete_work_package'
      DeleteWorkPackageTool.new.call(**arguments.deep_symbolize_keys)
    when 'list_assignable_users'
      ListAssignableUsersTool.new.call(**arguments.deep_symbolize_keys)
    else
      "❌ 未知的工具: #{tool_name}"
    end
    
    {
      jsonrpc: "2.0",
      id: id,
      result: {
        content: [
          {
            type: "text",
            text: result.to_s
          }
        ]
      }
    }
  end

  def ping_response(id)
    {
      jsonrpc: "2.0",
      id: id,
      result: { status: "pong" }
    }
  end

  def error_response(id, code, message)
    {
      jsonrpc: "2.0",
      id: id || 1, # Ensure id is never null
      error: {
        code: code,
        message: message
      }
    }
  end

  def ensure_local_request
    unless request.local?
      render json: { error: "Access denied. Only local requests are allowed." }, status: :forbidden
    end
  end
end