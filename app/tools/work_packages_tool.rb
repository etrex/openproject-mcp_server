class WorkPackagesTool < ApplicationTool
  def call(project_id:, limit: 20)
    # 驗證專案存在且使用者有存取權限
    project = Project.visible(current_user).find(project_id)
    
    # 取得該專案下的工作項目
    work_packages = WorkPackage.visible(current_user)
                              .where(project: project)
                              .includes(:status, :type, :author)
                              .limit(limit)
    
    if work_packages.empty?
      return "📋 專案 **#{project.name}** 中沒有找到任何工作項目"
    end
    
    # 格式化工作項目列表
    work_package_list = work_packages.map do |wp|
      "• **#{wp.subject}** (ID: #{wp.id})\n" \
      "  狀態: #{wp.status.name}\n" \
      "  類型: #{wp.type.name}\n" \
      "  作者: #{wp.author.name}\n" \
      "  描述: #{wp.description&.truncate(100) || '無描述'}\n" \
      "  更新時間: #{wp.updated_at.strftime('%Y-%m-%d %H:%M')}\n"
    end.join("\n")
    
    "📋 **專案 #{project.name} 的工作項目** (共 #{work_packages.count} 個):\n\n#{work_package_list}"
    
  rescue ActiveRecord::RecordNotFound
    "❌ 找不到 ID 為 #{project_id} 的專案，或您沒有存取權限"
  rescue => e
    "❌ 取得工作項目列表時發生錯誤: #{e.message}"
  end
end