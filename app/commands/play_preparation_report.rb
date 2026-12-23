# Text printed by the play:prepare task: party, game master (pseudo and
# readable identifier, never the e-mail address), party code and TV link.
class PlayPreparationReport
  DEFAULT_PLAY_PORT = 8484

  def initialize(result, env: ENV)
    @result = result
    @env = env
  end

  def lines
    party = @result.party
    [
      @result.created ? "Partie créée : #{party.name}" : "La partie « #{party.name} » existe déjà : rien n'a été créé (RECREER=1 pour en créer une nouvelle).",
      "MJ : #{@result.game_master.pseudo} (#{@result.game_master.readable_id})",
      "Code de partie : #{@result.code || 'aucun code actif (le MJ en génère un depuis l\'onglet Partie)'}",
      *tv_lines
    ]
  end

  private

  def tv_lines
    return [ "Lien TV : son adresse n'est affichée qu'à son ouverture ; le MJ en ouvre un nouveau depuis l'onglet Partie si besoin." ] if @result.tv_slug.nil?

    path = Rails.application.routes.url_helpers.tv_screen_path(slug: @result.tv_slug)
    [ "Lien TV (valable 12 h, prolongeable par le MJ) :", *base_urls.map { |base| "  #{base}#{path}" } ]
  end

  # Addresses of the application: the local play hosts, otherwise localhost.
  def base_urls
    return [ "http://localhost:#{@env.fetch('PORT', 3000)}" ] unless LocalPlay.enabled?(@env)

    port = @env["WM84_PLAY_PORT"].to_s.strip.presence || DEFAULT_PLAY_PORT
    LocalPlay::Network.hosts(@env).map { |host| "http://#{host}:#{port}" }
  end
end
