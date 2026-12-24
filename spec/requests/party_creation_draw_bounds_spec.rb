require "rails_helper"

# Technical bound of the number of elements drawn per section: an oversized
# number is a refusal written in French, never a server error.
RSpec.describe "Bounds of the draws of a party creation", type: :request do
  include AccountsHelpers
  include PartyCreationHelpers

  let!(:official) { official_universe_with_content }

  before { sign_in_through_form(create(:user)) }

  { weapons_count: "Nombre d'armes tirées", creatures_count: "Nombre de créatures tirées" }.each do |field, label|
    %w[1001 2147483648 99999999999].each do |value|
      it "refuses #{field} = #{value} (422) and writes nothing" do
        before = creation_row_counts
        create_party(creation_params(universe_id: official.id, field => value))

        expect(response).to have_http_status(:unprocessable_content)
        expect(CGI.unescapeHTML(response.body)).to include("doit être inférieur(e) ou égal(e) à 1000")
        expect(creation_row_counts).to eq(before)
      end
    end

    it "accepts #{field} = 1000" do
      create_party(creation_params(universe_id: official.id, field => "1000"))

      expect(Party.last.public_send(field)).to eq(1000)
    end

    it "names #{field} in French in its refusal" do
      party = build(:party, field => -1)
      party.validate

      expect(party.errors.full_messages_for(field)).to eq([ "#{label} doit être supérieur(e) ou égal(e) à 0" ])
    end
  end

  it "has a French label for the size and the pitch" do
    expect(Party.human_attribute_name(:size)).to eq("Taille de la partie")
    expect(Party.human_attribute_name(:pitch)).to eq("Pitch")
  end
end
