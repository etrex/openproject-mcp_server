class GetWorkPackageTool < ApplicationTool
  def call(work_package_id:)
    # 驗證工作項目存在且使用者有存取權限
    work_package = WorkPackage.visible(current_user)
                              .includes(:status, :type, :author, :assigned_to, :priority, :category, :version, :project, :parent)
                              .find(work_package_id)
    
    # 格式化完整的工作項目資訊
    result = format_complete_work_package(work_package)
    
    "📋 **工作項目完整資訊**\n\n#{result}"
    
  rescue ActiveRecord::RecordNotFound
    "❌ 找不到 ID 為 #{work_package_id} 的工作項目，或您沒有存取權限"
  rescue => e
    "❌ 取得工作項目時發生錯誤: #{e.message}"
  end
  
  private
  
  def format_complete_work_package(wp)
    result = []
    
    # 基本資訊
    result << "**基本資訊**"
    result << "• ID: #{wp.id}"
    result << "• 標題: #{wp.subject}"
    result << "• 專案: #{wp.project.name} (#{wp.project.identifier})"
    result << "• 類型: #{wp.type.name}"
    result << "• 狀態: #{wp.status.name}"
    result << "• 優先級: #{wp.priority&.name || '未設定'}"
    result << ""
    
    # 人員資訊
    result << "**人員資訊**"
    result << "• 建立者: #{wp.author.name}"
    result << "• 負責人: #{wp.assigned_to&.name || '未指派'}"
    result << ""
    
    # 時間資訊
    result << "**時間資訊**"
    result << "• 建立時間: #{wp.created_at.strftime('%Y-%m-%d %H:%M:%S')}"
    result << "• 更新時間: #{wp.updated_at.strftime('%Y-%m-%d %H:%M:%S')}"
    result << "• 開始日期: #{wp.start_date&.strftime('%Y-%m-%d') || '未設定'}"
    result << "• 到期日期: #{wp.due_date&.strftime('%Y-%m-%d') || '未設定'}"
    result << ""
    
    # 進度和工時資訊
    result << "**進度和工時**"
    result << "• 完成度: #{wp.done_ratio}%"
    result << "• 預估工時: #{wp.estimated_hours || '未設定'} 小時"
    result << "• 已花費工時: #{wp.spent_hours} 小時" if wp.respond_to?(:spent_hours)
    result << ""
    
    # 分類和版本
    if wp.category || wp.version
      result << "**分類和版本**"
      result << "• 分類: #{wp.category&.name || '未設定'}"
      result << "• 版本: #{wp.version&.name || '未設定'}"
      result << ""
    end
    
    # 父工作項目
    if wp.parent
      result << "**關聯項目**"
      result << "• 父工作項目: #{wp.parent.subject} (ID: #{wp.parent.id})"
      result << ""
    end
    
    # 描述
    if wp.description.present?
      result << "**描述**"
      result << wp.description
      result << ""
    end
    
    # 自定義欄位
    if wp.custom_field_values.any?
      result << "**自定義欄位**"
      wp.custom_field_values.each do |cfv|
        if cfv.value.present?
          result << "• #{cfv.custom_field.name}: #{cfv.value}"
        end
      end
      result << ""
    end
    
    result.join("\n")
  end
end