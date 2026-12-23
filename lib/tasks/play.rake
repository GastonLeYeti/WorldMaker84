# Tasks of the game at home (bin/play, docs/environnement-dev.md).
namespace :play do
  desc "Prepare the party ready to play: MJ=<readable id> [UNIVERS=<official universe>] [UNIVERS_DOSSIER=<seed folder>] [RECREER=1]"
  task prepare: :environment do
    folder = ENV["UNIVERS_DOSSIER"].to_s.strip
    universe_name = ENV["UNIVERS"].to_s.strip.presence
    universe_name ||= UniverseSeedLoader.load!(File.expand_path(folder)).name unless folder.empty?

    result = PlayPartyPreparation.new(game_master_id: ENV["MJ"], universe_name: universe_name, recreate: ENV["RECREER"] == "1").call
    PlayPreparationReport.new(result).lines.each { |line| puts line }
  rescue PlayPartyPreparation::Failure, UniverseSeedLoader::InvalidSeed => error
    abort "play:prepare : #{error.message}"
  end
end
