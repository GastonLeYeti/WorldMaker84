require "fileutils"
require "securerandom"

module LocalPlay
  # secret_key_base of the local play mode, generated on the first start in a
  # file ignored by git (config/*.key) and reused afterwards, so that sessions
  # survive a restart. Never versioned, never printed.
  module SecretKey
    # Default location, relative to the application root.
    RELATIVE_PATH = "config/local_play.key".freeze

    # Length in bytes of a generated key (hex-encoded: twice as many characters).
    BYTES = 64

    module_function

    # Key stored at +path+, created (owner read/write only) when the file is
    # missing or blank.
    def read_or_create(path)
      existing = File.exist?(path) ? File.read(path).strip : ""
      return existing unless existing.empty?

      key = SecureRandom.hex(BYTES)
      FileUtils.mkdir_p(File.dirname(path))
      File.open(path, File::WRONLY | File::CREAT | File::TRUNC, 0o600) { |file| file.write(key) }
      File.chmod(0o600, path)
      key
    end
  end
end
