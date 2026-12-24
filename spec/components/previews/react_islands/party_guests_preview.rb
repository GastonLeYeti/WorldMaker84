# Lookbook catalogue of the « Joueurs et invitations » block of the game
# master's Partie tab. The server is a double.
module ReactIslands
  # @logical_path Île React
  class PartyGuestsPreview < ViewComponent::Preview
    include Mounting

    PREPARED = [ { pseudo: "Maëlle", readable_id: "#MAE-1042" }, { pseudo: "Oren", readable_id: "#ORE-2210" } ].freeze
    PENDING = [ { id: 1, pseudo: "Selka", readable_id: "#SEL-3307" } ].freeze

    # @label Liste préparée, invitation en attente et code actif
    def default
      mount("party-guests", block_props(3), routes: [ code_route("k7PzQ2mVx9TrB4Ls") ])
    end

    # @label Table complète
    def full
      mount("party-guests", block_props(10), routes: [ code_route("k7PzQ2mVx9TrB4Ls") ])
    end

    # @label Rien de préparé, aucun code
    def empty
      mount("party-guests", block_props(0, prepared: [], pending: []), routes: [ code_route(nil) ])
    end

    # @label Partie fermée
    def closed
      mount("party-guests", block_props(4, closed: true))
    end

    private

    def code_route(code) = samples.route("/parties/#{Samples::PARTY_ID}/code", body: { code: code })

    def block_props(count, prepared: PREPARED, pending: PENDING, closed: false)
      { partyId: Samples::PARTY_ID, closed: closed, players: { count: count, max: 10 }, prepared: prepared, pending: pending,
        labels: samples.party_guests_labels }
    end
  end
end
