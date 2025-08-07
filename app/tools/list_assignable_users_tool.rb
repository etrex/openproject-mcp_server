class ListAssignableUsersTool < ApplicationTool
  def call(project_id: nil, include_groups: false, role_filter: nil, limit: 50)
    # 如果指定專案 ID，檢查專案存在且使用者有存取權限
    if project_id
      project = Project.visible(current_user).find(project_id)
      project_name = project.name
      assignable_users = get_project_assignable_users(project, role_filter)
    else
      # 取得所有可存取的使用者
      project = nil
      project_name = "全域"
      assignable_users = get_global_assignable_users(role_filter)
    end
    
    # 過濾並格式化使用者列表
    users_list = format_users_list(assignable_users, project, include_groups, limit)
    
    if users_list.empty?
      return "👥 **#{project_name}** 中沒有找到可分派任務的使用者"
    end
    
    result = ["👥 **可分派任務的使用者列表**"]
    result << ""
    result << "**範圍**: #{project_name}"
    result << "**總數**: #{users_list.count} 個使用者"
    
    if role_filter
      result << "**角色篩選**: #{role_filter}"
    end
    
    result << ""
    
    # 分組顯示：管理員、專案成員、其他使用者
    admin_users = users_list.select { |u| u[:is_admin] }
    project_members = users_list.select { |u| u[:is_project_member] && !u[:is_admin] }
    other_users = users_list.reject { |u| u[:is_admin] || u[:is_project_member] }
    
    if admin_users.any?
      result << "**👑 管理員** (#{admin_users.count} 個):"
      admin_users.each do |user|
        result << format_user_line(user)
      end
      result << ""
    end
    
    if project_members.any?
      result << "**👤 專案成員** (#{project_members.count} 個):"
      project_members.each do |user|
        result << format_user_line(user)
      end
      result << ""
    end
    
    if other_users.any?
      result << "**🌐 其他可存取使用者** (#{other_users.count} 個):"
      other_users.each do |user|
        result << format_user_line(user)
      end
      result << ""
    end
    
    if role_filter
      result << "**💡 提示**: 使用 `role_filter` 參數篩選特定角色的使用者"
    else
      result << "**💡 提示**: 可使用 `role_filter` 參數篩選特定角色 (如 'Project admin', 'Member' 等)"
    end
    
    result.join("\n")
    
  rescue ActiveRecord::RecordNotFound
    "❌ 找不到 ID 為 #{project_id} 的專案，或您沒有存取權限"
  rescue => e
    "❌ 取得可分派使用者列表時發生錯誤: #{e.message}"
  end
  
  private
  
  def get_project_assignable_users(project, role_filter)
    # 取得專案中可分派任務的使用者
    users = User.active.select do |user|
      user.allowed_in_project?(:view_work_packages, project)
    end
    
    # 如果有角色篩選
    if role_filter.present?
      users = users.select do |user|
        member = project.members.where(user_id: user.id).first
        if member
          member.roles.any? { |role| role.name.downcase.include?(role_filter.downcase) }
        else
          # 非專案成員但是管理員，檢查是否符合篩選
          user.admin? && 'admin'.include?(role_filter.downcase)
        end
      end
    end
    
    users
  end
  
  def get_global_assignable_users(role_filter)
    # 取得所有活躍使用者
    users = User.active.to_a
    
    # 如果有角色篩選
    if role_filter.present?
      users = users.select do |user|
        if user.admin?
          'admin'.include?(role_filter.downcase)
        else
          # 檢查使用者在任何專案中是否有符合篩選的角色
          user.members.joins(:roles).any? do |member|
            member.roles.any? { |role| role.name.downcase.include?(role_filter.downcase) }
          end
        end
      end
    end
    
    users
  end
  
  def format_users_list(users, project, include_groups, limit)
    users_data = users.first(limit).map do |user|
      user_data = {
        id: user.id,
        name: user.name,
        email: user.mail,
        login: user.login,
        is_admin: user.admin?,
        is_active: user.active?,
        last_login: user.last_login_on,
        is_project_member: false,
        project_roles: []
      }
      
      # 如果是特定專案，取得該專案中的角色
      if project
        member = project.members.where(user_id: user.id).first
        if member
          user_data[:is_project_member] = true
          user_data[:project_roles] = member.roles.map(&:name)
        end
      else
        # 全域查詢，取得使用者參與的專案數量
        user_data[:projects_count] = user.members.joins(:project).where(projects: { active: true }).count
      end
      
      user_data
    end
    
    # 按優先順序排序：管理員 > 專案成員 > 其他 > 按名稱
    users_data.sort_by do |user|
      [
        user[:is_admin] ? 0 : 1,
        user[:is_project_member] ? 0 : 1,
        user[:name].downcase
      ]
    end
  end
  
  def format_user_line(user)
    line = "• **#{user[:name]}** (ID: #{user[:id]})"
    line += " - #{user[:email]}" if user[:email].present?
    
    if user[:project_roles].any?
      line += "\n  角色: #{user[:project_roles].join(', ')}"
    end
    
    if user.key?(:projects_count) && user[:projects_count] > 0
      line += "\n  參與專案數: #{user[:projects_count]} 個"
    end
    
    if user[:last_login]
      line += "\n  最後登入: #{user[:last_login].strftime('%Y-%m-%d %H:%M')}"
    else
      line += "\n  最後登入: 從未登入"
    end
    
    line
  end
  
  def get_available_roles(project)
    if project
      project.members.joins(:roles).distinct.pluck('roles.name').sort
    else
      Role.where.not(builtin: Role::BUILTIN_NON_MEMBER).pluck(:name).sort
    end
  end
end