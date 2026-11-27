module DevSupport
  # Reads .env.example, the list of the environment variables the application
  # reads. A variable is required when the comment block right above it
  # contains the marker "[required]".
  class EnvExample
    REQUIRED_MARKER = "[required]".freeze
    ASSIGNMENT = /\A\s*(?:export\s+)?([A-Z][A-Z0-9_]*)=/

    # +path+ is the path of the .env.example file.
    def initialize(path)
      @path = path
    end

    # Names of the variables marked as required.
    def required_variables
      comment_block = []
      File.readlines(@path, chomp: true).each_with_object([]) do |line, required|
        if line.lstrip.start_with?("#")
          comment_block << line
        elsif (match = line.match(ASSIGNMENT))
          required << match[1] if comment_block.any? { |comment| comment.include?(REQUIRED_MARKER) }
          comment_block = []
        else
          comment_block = []
        end
      end
    end

    # Required variables that are unset or blank in +env+.
    def missing_variables(env = ENV)
      required_variables.select { |name| env[name].to_s.strip.empty? }
    end
  end
end
