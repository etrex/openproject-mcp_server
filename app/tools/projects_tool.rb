class ProjectsTool < ApplicationTool
  def call(limit: 20)
    # 取得使用者可見的專案
    projects = Project.visible(current_user).active.limit(limit)
    
    if projects.empty?
      return "📁 沒有找到任何專案"
    end
    
    # 格式化專案列表
    project_list = projects.map do |project|
      "• **#{project.name}** (ID: #{project.id})\n" \
      "  識別碼: #{project.identifier}\n" \
      "  描述: #{project.description&.truncate(100) || '無描述'}\n" \
      "  工作項目數量: #{project.work_packages.count}\n"
    end.join("\n")
    
    "📁 **專案列表** (共 #{projects.count} 個):\n\n#{project_list}"
  rescue => e
    "❌ 取得專案列表時發生錯誤: #{e.message}"
  end
end