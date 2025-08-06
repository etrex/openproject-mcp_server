class CreateWorkPackageTool < ApplicationTool
  def call(project_id:, subject:, **attributes)
    # 驗證專案存在且使用者有存取權限
    project = Project.visible(current_user).find(project_id)
    
    # 檢查使用者是否有建立工作項目的權限
    unless current_user.allowed_in_project?(:add_work_packages, project)
      return "❌ 您沒有在專案 **#{project.name}** 中建立工作項目的權限"
    end
    
    # 準備基本屬性
    work_package_attributes = {
      project: project,
      subject: subject.to_s.strip,
      author: current_user
    }
    
    # 設定預設值
    work_package_attributes[:status] = Status.default
    work_package_attributes[:priority] = IssuePriority.default
    work_package_attributes[:type] = project.types.first || Type.first
    
    validation_errors = []
    
    # 處理其他可選屬性
    attributes.each do |key, value|
      case key.to_s
      when 'description'
        work_package_attributes[:description] = value.to_s if value.present?
      when 'type_id'
        type = Type.find_by(id: value)
        if type && project.types.include?(type)
          work_package_attributes[:type] = type
        else
          validation_errors << "無效的類型 ID: #{value}. 此專案可用的類型: #{project.types.map { |t| "#{t.id}:#{t.name}" }.join(", ")}"
        end
      when 'status_id'
        if validate_status(value)
          work_package_attributes[:status_id] = value
        else
          validation_errors << "無效的狀態 ID: #{value}. 可用選項: #{get_status_options}"
        end
      when 'priority_id'
        if validate_priority(value)
          work_package_attributes[:priority_id] = value
        else
          validation_errors << "無效的優先級 ID: #{value}. 可用選項: #{get_priority_options}"
        end
      when 'assigned_to_id'
        if value.present? && value != 0
          if validate_user(value, project)
            work_package_attributes[:assigned_to_id] = value
          else
            validation_errors << "無效的負責人 ID: #{value} 或該使用者無權限存取此專案"
          end
        end
      when 'responsible_id'
        if value.present? && value != 0
          if validate_user(value, project)
            work_package_attributes[:responsible_id] = value
          else
            validation_errors << "無效的責任人 ID: #{value} 或該使用者無權限存取此專案"
          end
        end
      when 'category_id'
        if value.present? && value != 0
          if validate_category(value, project)
            work_package_attributes[:category_id] = value
          else
            validation_errors << "無效的分類 ID: #{value} 或該分類不屬於此專案"
          end
        end
      when 'version_id'
        if value.present? && value != 0
          if validate_version(value, project)
            work_package_attributes[:version_id] = value
          else
            validation_errors << "無效的版本 ID: #{value} 或該版本不屬於此專案"
          end
        end
      when 'start_date'
        if value.present?
          begin
            work_package_attributes[:start_date] = Date.parse(value.to_s)
          rescue ArgumentError
            validation_errors << "無效的開始日期格式: #{value}. 請使用 YYYY-MM-DD 格式"
          end
        end
      when 'due_date'
        if value.present?
          begin
            work_package_attributes[:due_date] = Date.parse(value.to_s)
          rescue ArgumentError
            validation_errors << "無效的到期日期格式: #{value}. 請使用 YYYY-MM-DD 格式"
          end
        end
      when 'estimated_hours'
        if value.present?
          begin
            hours = Float(value)
            work_package_attributes[:estimated_hours] = hours >= 0 ? hours : nil
          rescue ArgumentError
            validation_errors << "無效的預估工時: #{value}. 請輸入數字"
          end
        end
      when 'done_ratio'
        if value.present?
          ratio = value.to_i
          if ratio >= 0 && ratio <= 100
            work_package_attributes[:done_ratio] = ratio
          else
            validation_errors << "完成度必須在 0-100 之間: #{value}"
          end
        end
      when 'story_points'
        if value.present?
          points = value.to_i
          work_package_attributes[:story_points] = points >= 0 ? points : nil
        end
      when 'parent_id'
        if value.present? && value != 0
          if validate_parent_work_package(value, project)
            work_package_attributes[:parent_id] = value
          else
            validation_errors << "無效的父工作項目 ID: #{value}"
          end
        end
      else
        validation_errors << "不支援的欄位: #{key}"
      end
    end
    
    # 如果有驗證錯誤，回傳錯誤訊息
    unless validation_errors.empty?
      return "❌ **驗證錯誤**:\n#{validation_errors.map { |e| "• #{e}" }.join("\n")}\n\n#{get_field_help(project)}"
    end
    
    # 檢查必填欄位
    if work_package_attributes[:subject].blank?
      return "❌ 工作項目標題不能為空"
    end
    
    # 建立工作項目
    work_package = WorkPackage.new(work_package_attributes)
    
    if work_package.save
      format_create_success(work_package)
    else
      "❌ **建立工作項目失敗**:\n#{work_package.errors.full_messages.map { |e| "• #{e}" }.join("\n")}"
    end
    
  rescue ActiveRecord::RecordNotFound
    "❌ 找不到 ID 為 #{project_id} 的專案，或您沒有存取權限"
  rescue => e
    "❌ 建立工作項目時發生錯誤: #{e.message}"
  end
  
  private
  
  def validate_status(status_id)
    Status.exists?(id: status_id)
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
  
  def validate_parent_work_package(parent_id, project)
    parent = WorkPackage.find_by(id: parent_id)
    return false unless parent
    return false if parent.project_id != project.id # 必須在同一專案
    true
  end
  
  def get_status_options
    Status.all.map { |s| "#{s.id}:#{s.name}" }.join(", ")
  end
  
  def get_priority_options
    IssuePriority.all.map { |p| "#{p.id}:#{p.name}" }.join(", ")
  end
  
  def get_field_help(project)
    project_types = project.types.map { |t| "#{t.id}:#{t.name}" }.join(", ")
    project_categories = project.categories.map { |c| "#{c.id}:#{c.name}" }.join(", ")
    project_versions = project.versions.map { |v| "#{v.id}:#{v.name}" }.join(", ")
    
    <<~HELP
    
    **📋 可用欄位說明:**
    
    **必填欄位:**
    • `project_id` - 專案 ID (必填)
    • `subject` - 標題 (必填)
    
    **基本資訊:**
    • `description` - 描述 (字串，可為空)
    • `type_id` - 類型 ID (此專案可用: #{project_types.present? ? project_types : '無'})
    • `status_id` - 狀態 ID (#{get_status_options})
    • `priority_id` - 優先級 ID (#{get_priority_options})
    
    **人員指派:**
    • `assigned_to_id` - 負責人 ID (數字)
    • `responsible_id` - 責任人 ID (數字)
    
    **分類和版本:**
    • `category_id` - 分類 ID (此專案可用: #{project_categories.present? ? project_categories : '無'})
    • `version_id` - 版本 ID (此專案可用: #{project_versions.present? ? project_versions : '無'})
    
    **時間相關:**
    • `start_date` - 開始日期 (YYYY-MM-DD 格式)
    • `due_date` - 到期日期 (YYYY-MM-DD 格式)
    • `estimated_hours` - 預估工時 (數字)
    
    **進度:**
    • `done_ratio` - 完成度 (0-100 的整數)
    • `story_points` - 故事點數 (數字)
    
    **關聯:**
    • `parent_id` - 父工作項目 ID (數字)
    HELP
  end
  
  def format_create_success(work_package)
    result = ["✅ **工作項目建立成功**"]
    result << ""
    result << "**基本資訊:**"
    result << "• ID: #{work_package.id}"
    result << "• 標題: #{work_package.subject}"
    result << "• 專案: #{work_package.project.name}"
    result << "• 類型: #{work_package.type.name}"
    result << "• 狀態: #{work_package.status.name}"
    result << "• 優先級: #{work_package.priority.name}"
    result << "• 建立者: #{work_package.author.name}"
    result << ""
    
    if work_package.description.present?
      result << "**描述:**"
      result << work_package.description
      result << ""
    end
    
    if work_package.assigned_to || work_package.responsible
      result << "**人員指派:**"
      result << "• 負責人: #{work_package.assigned_to&.name || '未指派'}"
      result << "• 責任人: #{work_package.responsible&.name || '未指派'}"
      result << ""
    end
    
    if work_package.start_date || work_package.due_date || work_package.estimated_hours
      result << "**時間資訊:**"
      result << "• 開始日期: #{work_package.start_date&.strftime('%Y-%m-%d') || '未設定'}"
      result << "• 到期日期: #{work_package.due_date&.strftime('%Y-%m-%d') || '未設定'}"
      result << "• 預估工時: #{work_package.estimated_hours || '未設定'} 小時"
      result << ""
    end
    
    result << "• 建立時間: #{work_package.created_at.strftime('%Y-%m-%d %H:%M:%S')}"
    
    result.join("\n")
  end
end