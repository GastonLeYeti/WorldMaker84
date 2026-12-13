# Stack of the players' pawns in the party bar: full when the player is
# connected, dashed when offline, always a shape and an initial (PawnComponent),
# never the colour alone; the state is also written for assistive technology.
# "TV connectée" is for the game master's eyes only. The component only
# displays what it is given: the presence itself comes from the server.
class PresenceStackComponent < ViewComponent::Base
  Player = Struct.new(:name, :online, keyword_init: true)

  # +players+: [Player]; +role+: "gm" or "player"; +tv_connected+: whether a TV
  # screen is paired and connected (shown to the game master only).
  def initialize(players:, role:, tv_connected: false)
    @players = players
    @role = role.to_s
    @tv_connected = tv_connected
    super()
  end

  attr_reader :players

  def show_tv? = @role == "gm" && @tv_connected

  def state_of(player) = player.online ? :present : :offline

  def state_text(player)
    t(player.online ? "library_tv.presence_stack.online" : "library_tv.presence_stack.offline", name: player.name)
  end
end
