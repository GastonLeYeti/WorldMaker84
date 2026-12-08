# Entry points of the asynchronous generation of a party. The generation never
# runs in the request cycle: callers only enqueue it with +launch+.
module PartyGeneration
  # Enqueues the generation of +party+ (the identifier is the only job
  # argument) and returns at once; the party is expected to be "generating".
  def self.launch(party)
    PartyGenerationJob.perform_later(party.id)
  end

  # Generation seam, run by PartyGenerationJob only. A normal return means
  # success, any StandardError means failure. The content generation (bible,
  # map, population) and the AI provider are deferred: nothing is generated yet.
  def self.generate(_party); end
end
