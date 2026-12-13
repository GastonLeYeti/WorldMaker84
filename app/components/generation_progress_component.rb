# Progress of the generation of a party, batch by batch (bible, map,
# population): running, done, or failed with a "Relancer" button. The server
# decides every status; the component only displays them. It also carries the
# common states of a plane: empty (no batch yet), loading (skeleton) and error
# (message, "Réessayer", role="alert").
class GenerationProgressComponent < ViewComponent::Base
  BATCHES = %i[bible map population].freeze
  STATUSES = { running: :accent, done: :success, failed: :danger }.freeze
  STATES = %i[ready loading error].freeze

  Batch = Struct.new(:key, :status, :retry_path, keyword_init: true) do
    def initialize(key:, status:, retry_path: nil)
      raise ArgumentError, "unknown batch #{key.inspect}" unless BATCHES.include?(key)
      raise ArgumentError, "unknown status #{status.inspect}" unless STATUSES.key?(status)

      super
    end
  end

  # +batches+: [Batch]; +state+: :ready, :loading or :error (the batches could
  # not be read); +retry_url+: where "Réessayer" goes in the error state.
  def initialize(batches: [], state: :ready, retry_url: nil)
    raise ArgumentError, "unknown state #{state.inspect}" unless STATES.include?(state)

    @batches = batches
    @state = state
    @retry_url = retry_url
    @title_id = "generation-progress-#{SecureRandom.hex(4)}"
    super()
  end

  attr_reader :batches, :state, :retry_url, :title_id

  def batch_name(batch) = t("library_tv.generation_progress.batches.#{batch.key}")

  def status_text(batch) = t("library_tv.generation_progress.status.#{batch.status}")

  def status_tone(batch) = STATUSES.fetch(batch.status)

  def retryable?(batch) = batch.status == :failed && batch.retry_path.present?
end
