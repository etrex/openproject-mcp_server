class DeleteWorkPackageTool < ApplicationTool
  def call(work_package_id:, force: false)
    # 驗證工作項目存在且使用者有存取權限
    work_package = WorkPackage.visible(current_user).find(work_package_id)
    
    # 檢查使用者是否有刪除工作項目的權限
    unless current_user.allowed_in_project?(:delete_work_packages, work_package.project)
      return "❌ 您沒有刪除專案 **#{work_package.project.name}** 中工作項目的權限"
    end
    
    # 儲存工作項目資訊以供確認訊息使用
    work_package_info = {
      id: work_package.id,
      subject: work_package.subject,
      project_name: work_package.project.name,
      type_name: work_package.type.name,
      status_name: work_package.status.name,
      author_name: work_package.author.name,
      created_at: work_package.created_at,
      has_time_entries: work_package.time_entries.exists?,
      has_children: work_package.children.exists?,
      children_count: work_package.children.count,
      time_entries_count: work_package.time_entries.count
    }
    
    # 檢查是否有相關聯的資料
    blocking_conditions = []
    
    # 檢查是否有子工作項目
    if work_package_info[:has_children]
      blocking_conditions << "有 #{work_package_info[:children_count]} 個子工作項目"
    end
    
    # 檢查是否有時間記錄
    if work_package_info[:has_time_entries] && !force
      blocking_conditions << "有 #{work_package_info[:time_entries_count]} 筆時間記錄"
    end
    
    # 檢查是否有其他相關聯的資料
    relations_count = work_package.relations.count
    if relations_count > 0 && !force
      blocking_conditions << "有 #{relations_count} 個工作項目關聯"
    end
    
    # 如果有阻礙刪除的條件且未使用強制刪除
    if blocking_conditions.any? && !force
      warning_message = format_deletion_warning(work_package_info, blocking_conditions)
      return warning_message
    end
    
    # 執行刪除
    begin
      # 如果強制刪除，先處理相關聯的資料
      if force
        # 刪除時間記錄
        work_package.time_entries.delete_all if work_package_info[:has_time_entries]
        
        # 刪除工作項目關聯
        work_package.relations.delete_all
      end
      
      work_package.destroy!
      
      format_deletion_success(work_package_info)
      
    rescue ActiveRecord::RecordNotDestroyed => e
      "❌ **刪除失敗**:\n#{e.record.errors.full_messages.map { |msg| "• #{msg}" }.join("\n")}"
    rescue => e
      "❌ 刪除工作項目時發生錯誤: #{e.message}"
    end
    
  rescue ActiveRecord::RecordNotFound
    "❌ 找不到 ID 為 #{work_package_id} 的工作項目，或您沒有存取權限"
  rescue => e
    "❌ 處理刪除請求時發生錯誤: #{e.message}"
  end
  
  private
  
  def format_deletion_warning(work_package_info, blocking_conditions)
    result = ["⚠️ **無法刪除工作項目**"]
    result << ""
    result << "**工作項目資訊:**"
    result << "• ID: #{work_package_info[:id]}"
    result << "• 標題: #{work_package_info[:subject]}"
    result << "• 專案: #{work_package_info[:project_name]}"
    result << "• 類型: #{work_package_info[:type_name]}"
    result << "• 狀態: #{work_package_info[:status_name]}"
    result << ""
    result << "**阻礙刪除的原因:**"
    blocking_conditions.each do |condition|
      result << "• #{condition}"
    end
    result << ""
    result << "**解決方案:**"
    
    if work_package_info[:has_children]
      result << "• 先刪除或移動所有子工作項目"
    end
    
    if work_package_info[:has_time_entries]
      result << "• 刪除相關的時間記錄，或使用 `force: true` 強制刪除"
    end
    
    result << "• 或者使用 `force: true` 參數強制刪除（將同時刪除所有相關資料）"
    result << ""
    result << "**⚠️ 警告**: 使用 `force: true` 將永久刪除此工作項目及其所有相關資料，此操作無法復原！"
    
    result.join("\n")
  end
  
  def format_deletion_success(work_package_info)
    result = ["✅ **工作項目已成功刪除**"]
    result << ""
    result << "**已刪除的工作項目資訊:**"
    result << "• ID: #{work_package_info[:id]}"
    result << "• 標題: #{work_package_info[:subject]}"
    result << "• 專案: #{work_package_info[:project_name]}"
    result << "• 類型: #{work_package_info[:type_name]}"
    result << "• 狀態: #{work_package_info[:status_name]}"
    result << "• 建立者: #{work_package_info[:author_name]}"
    result << "• 建立時間: #{work_package_info[:created_at].strftime('%Y-%m-%d %H:%M:%S')}"
    result << ""
    
    deleted_items = []
    if work_package_info[:has_time_entries]
      deleted_items << "#{work_package_info[:time_entries_count]} 筆時間記錄"
    end
    if work_package_info[:has_children]
      deleted_items << "#{work_package_info[:children_count]} 個子工作項目關聯"
    end
    
    if deleted_items.any?
      result << "**同時刪除的相關資料:**"
      deleted_items.each do |item|
        result << "• #{item}"
      end
      result << ""
    end
    
    result << "⚠️ **注意**: 此操作已永久生效，無法復原"
    
    result.join("\n")
  end
end