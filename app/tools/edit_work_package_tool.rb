class EditWorkPackageTool < ApplicationTool
  def call(work_package_id:, **attributes)
    # 驗證工作項目存在且使用者有存取權限
    work_package = WorkPackage.visible(current_user).find(work_package_id)
    
    # 過濾並更新允許的屬性
    updated_attributes = {}
    validation_errors = []
    
    # 處理每個可能的屬性
    attributes.each do |key, value|
      case key.to_s
      when 'subject'
        updated_attributes[:subject] = value.to_s if value.present?
      when 'description'
        updated_attributes[:description] = value.to_s
      when 'status_id'
        if validate_status(value)
          updated_attributes[:status_id] = value
        else
          validation_errors << "無效的狀態 ID: #{value}. 可用選項: #{get_status_options}"
        end
      when 'type_id'
        if validate_type(value)
          updated_attributes[:type_id] = value
        else
          validation_errors << "無效的類型 ID: #{value}. 可用選項: #{get_type_options}"
        end
      when 'priority_id'
        if validate_priority(value)
          updated_attributes[:priority_id] = value
        else
          validation_errors << "無效的優先級 ID: #{value}. 可用選項: #{get_priority_options}"
        end
      when 'assigned_to_id'
        if value.nil? || value == 0
          updated_attributes[:assigned_to_id] = nil
        elsif validate_user(value, work_package.project)
          updated_attributes[:assigned_to_id] = value
        else
          validation_errors << "無效的負責人 ID: #{value} 或該使用者無權限存取此專案"
        end
      when 'responsible_id'
        if value.nil? || value == 0
          updated_attributes[:responsible_id] = nil
        elsif validate_user(value, work_package.project)
          updated_attributes[:responsible_id] = value
        else
          validation_errors << "無效的責任人 ID: #{value} 或該使用者無權限存取此專案"
        end
      when 'category_id'
        if value.nil? || value == 0
          updated_attributes[:category_id] = nil
        elsif validate_category(value, work_package.project)
          updated_attributes[:category_id] = value
        else
          validation_errors << "無效的分類 ID: #{value} 或該分類不屬於此專案"
        end
      when 'version_id'
        if value.nil? || value == 0
          updated_attributes[:version_id] = nil
        elsif validate_version(value, work_package.project)
          updated_attributes[:version_id] = value
        else
          validation_errors << "無效的版本 ID: #{value} 或該版本不屬於此專案"
        end
      when 'start_date'
        if value.present?
          begin
            updated_attributes[:start_date] = Date.parse(value.to_s)
          rescue ArgumentError
            validation_errors << "無效的開始日期格式: #{value}. 請使用 YYYY-MM-DD 格式"
          end
        else
          updated_attributes[:start_date] = nil
        end
      when 'due_date'
        if value.present?
          begin
            updated_attributes[:due_date] = Date.parse(value.to_s)
          rescue ArgumentError
            validation_errors << "無效的到期日期格式: #{value}. 請使用 YYYY-MM-DD 格式"
          end
        else
          updated_attributes[:due_date] = nil
        end
      when 'estimated_hours'
        if value.present?
          begin
            hours = Float(value)
            updated_attributes[:estimated_hours] = hours >= 0 ? hours : nil
          rescue ArgumentError
            validation_errors << "無效的預估工時: #{value}. 請輸入數字"
          end
        else
          updated_attributes[:estimated_hours] = nil
        end
      when 'done_ratio'
        if value.present?
          ratio = value.to_i
          if ratio >= 0 && ratio <= 100
            updated_attributes[:done_ratio] = ratio
          else
            validation_errors << "完成度必須在 0-100 之間: #{value}"
          end
        end
      when 'story_points'
        if value.present?
          points = value.to_i
          updated_attributes[:story_points] = points >= 0 ? points : nil
        else
          updated_attributes[:story_points] = nil
        end
      when 'remaining_hours'
        if value.present?
          begin
            hours = Float(value)
            updated_attributes[:remaining_hours] = hours >= 0 ? hours : nil
          rescue ArgumentError
            validation_errors << "無效的剩餘工時: #{value}. 請輸入數字"
          end
        else
          updated_attributes[:remaining_hours] = nil
        end
      when 'parent_id'
        if value.nil? || value == 0
          updated_attributes[:parent_id] = nil
        elsif validate_parent_work_package(value, work_package)
          updated_attributes[:parent_id] = value
        else
          validation_errors << "無效的父工作項目 ID: #{value}"
        end
      else
        validation_errors << "不支援的欄位: #{key}"
      end
    end
    
    # 如果有驗證錯誤，回傳錯誤訊息
    unless validation_errors.empty?
      return "❌ **驗證錯誤**:\n#{validation_errors.map { |e| "• #{e}" }.join("\n")}\n\n#{get_field_help}"
    end
    
    # 如果沒有要更新的屬性
    if updated_attributes.empty?
      return "⚠️ 沒有指定要更新的欄位"
    end
    
    # 更新工作項目
    if work_package.update(updated_attributes)
      format_update_success(work_package, updated_attributes.keys)
    else
      "❌ **更新失敗**:\n#{work_package.errors.full_messages.map { |e| "• #{e}" }.join("\n")}"
    end
    
  rescue ActiveRecord::RecordNotFound
    "❌ 找不到 ID 為 #{work_package_id} 的工作項目，或您沒有存取權限"
  rescue => e
    "❌ 更新工作項目時發生錯誤: #{e.message}"
  end
  
  private
  
  def validate_status(status_id)
    Status.exists?(id: status_id)
  end
  
  def validate_type(type_id)
    Type.exists?(id: type_id)
  end
  
  def validate_priority(priority_id)
    IssuePriority.exists?(id: priority_id)
  end
  
  def validate_user(user_id, project)
    user = Principal.find_by(id: user_id)
    user && user.is_a?(User) && user.allowed_in_project?(:view_work_packages, project)
  end
  
  def validate_category(category_id, project)
    Category.exists?(id: category_id, project: project)
  end
  
  def validate_version(version_id, project)
    Version.exists?(id: version_id, project: project)
  end
  
  def validate_parent_work_package(parent_id, current_work_package)
    parent = WorkPackage.find_by(id: parent_id)
    return false unless parent
    return false if parent.id == current_work_package.id # 不能設定自己為父項目
    return false if parent.project_id != current_work_package.project_id # 必須在同一專案
    true
  end
  
  def get_status_options
    Status.all.map { |s| "#{s.id}:#{s.name}" }.join(", ")
  end
  
  def get_type_options
    Type.all.map { |t| "#{t.id}:#{t.name}" }.join(", ")
  end
  
  def get_priority_options
    IssuePriority.all.map { |p| "#{p.id}:#{p.name}" }.join(", ")
  end
  
  def get_field_help
    <<~HELP
    
    **📋 可用欄位說明:**
    
    **基本資訊:**
    • `subject` - 標題 (字串)
    • `description` - 描述 (字串，可為空)
    • `status_id` - 狀態 ID (#{get_status_options})
    • `type_id` - 類型 ID (#{get_type_options})
    • `priority_id` - 優先級 ID (#{get_priority_options})
    
    **人員指派:**
    • `assigned_to_id` - 負責人 ID (數字，設為 0 或 null 表示取消指派)
    • `responsible_id` - 責任人 ID (數字，設為 0 或 null 表示取消指派)
    
    **分類和版本:**
    • `category_id` - 分類 ID (數字，設為 0 或 null 表示清除)
    • `version_id` - 版本 ID (數字，設為 0 或 null 表示清除)
    
    **時間相關:**
    • `start_date` - 開始日期 (YYYY-MM-DD 格式)
    • `due_date` - 到期日期 (YYYY-MM-DD 格式)
    • `estimated_hours` - 預估工時 (數字)
    • `remaining_hours` - 剩餘工時 (數字)
    
    **進度:**
    • `done_ratio` - 完成度 (0-100 的整數)
    • `story_points` - 故事點數 (數字)
    
    **關聯:**
    • `parent_id` - 父工作項目 ID (數字，設為 0 或 null 表示清除)
    HELP
  end
  
  def format_update_success(work_package, updated_fields)
    result = ["✅ **工作項目更新成功**"]
    result << ""
    result << "**基本資訊:**"
    result << "• ID: #{work_package.id}"
    result << "• 標題: #{work_package.subject}"
    result << "• 專案: #{work_package.project.name}"
    result << ""
    result << "**已更新的欄位:**"
    
    updated_fields.each do |field|
      case field.to_s
      when 'subject'
        result << "• 標題: #{work_package.subject}"
      when 'description'
        result << "• 描述: #{work_package.description.present? ? work_package.description.truncate(50) : '(已清空)'}"
      when 'status_id'
        result << "• 狀態: #{work_package.status.name}"
      when 'type_id'
        result << "• 類型: #{work_package.type.name}"
      when 'priority_id'
        result << "• 優先級: #{work_package.priority.name}"
      when 'assigned_to_id'
        result << "• 負責人: #{work_package.assigned_to&.name || '未指派'}"
      when 'responsible_id'
        result << "• 責任人: #{work_package.responsible&.name || '未指派'}"
      when 'category_id'
        result << "• 分類: #{work_package.category&.name || '無'}"
      when 'version_id'
        result << "• 版本: #{work_package.version&.name || '無'}"
      when 'start_date'
        result << "• 開始日期: #{work_package.start_date&.strftime('%Y-%m-%d') || '未設定'}"
      when 'due_date'
        result << "• 到期日期: #{work_package.due_date&.strftime('%Y-%m-%d') || '未設定'}"
      when 'estimated_hours'
        result << "• 預估工時: #{work_package.estimated_hours || '未設定'} 小時"
      when 'remaining_hours'
        result << "• 剩餘工時: #{work_package.remaining_hours || '未設定'} 小時"
      when 'done_ratio'
        result << "• 完成度: #{work_package.done_ratio}%"
      when 'story_points'
        result << "• 故事點數: #{work_package.story_points || '未設定'}"
      when 'parent_id'
        result << "• 父工作項目: #{work_package.parent&.subject || '無'}"
      end
    end
    
    result.join("\n")
  end
end