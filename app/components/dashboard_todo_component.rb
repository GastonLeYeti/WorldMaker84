# "À faire" panel of the dashboard: what waits for the account, one task per
# item. The tasks are the ones of the product rules: invitations to answer, a
# sheet to create for every joined party without one, a session to answer for
# every proposed session, and, for a game master, the generations to relaunch.
# The component displays the tasks it is given; the server lists them.
class DashboardTodoComponent < ViewComponent::Base
  KINDS = { invitation: :people, sheet: :sheets, session: :calendar, failed: :alert }.freeze

  # +kind+: one of KINDS; +party+ and +detail+ (inviter, date) fill the text;
  # +path+ is the target of the action; +decline_path+ only for an invitation.
  Task = Struct.new(:kind, :party, :detail, :path, :decline_path, keyword_init: true) do
    def initialize(kind:, party:, path:, detail: nil, decline_path: nil)
      raise ArgumentError, "unknown task #{kind.inspect}" unless KINDS.key?(kind)

      super
    end
  end

  def initialize(tasks: [])
    @tasks = tasks
    @title_id = "dashboard-todo-#{SecureRandom.hex(4)}"
    super()
  end

  attr_reader :tasks, :title_id

  def icon_of(task) = KINDS.fetch(task.kind)

  def title_of(task) = t("library_tv.dashboard_todo.#{task.kind}")

  def text_of(task)
    key = "library_tv.dashboard_todo.#{task.kind}_text"
    t(key, party: task.party, gm: task.detail, date: task.detail)
  end
end
