# Devise stores « already signed in » in flash[:alert], but it is information,
# not an error: it is announced as a status (notice) by the common layout.
Rails.application.config.to_prepare do
  DeviseNoticeForAlreadyAuthenticated = Module.new do
    def set_flash_message(key, kind, options = {})
      key = :notice if kind.to_s == "already_authenticated"
      super(key, kind, options)
    end
  end
  DeviseController.prepend(DeviseNoticeForAlreadyAuthenticated) unless DeviseController < DeviseNoticeForAlreadyAuthenticated
end
