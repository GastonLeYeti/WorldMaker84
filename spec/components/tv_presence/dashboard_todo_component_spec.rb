require "rails_helper"

RSpec.describe DashboardTodoComponent, type: :component do
  let(:task) { described_class::Task }
  let(:tasks) do
    [ task.new(kind: :invitation, party: "Valmorne", detail: "Selka", path: "/accept", decline_path: "/decline"),
      task.new(kind: :sheet, party: "Ivoire", path: "/sheet"),
      task.new(kind: :session, party: "Nord", detail: "samedi 19 décembre", path: "/session"),
      task.new(kind: :failed, party: "Vaalen", path: "/retry") ]
  end

  subject(:node) { render_inline(described_class.new(tasks: tasks)) }

  it "lists the four kinds of tasks with their count" do
    expect(node.css(".dashboard__task").map { |item| item.at_css(".dashboard__task-kind").text }).to eq(
      [ "Invitation reçue", "Fiche à créer", "Séance proposée", "Génération en échec" ]
    )
    expect(node.at_css(".dashboard__list-count").text).to eq("4")
  end

  it "answers an invitation with two POST forms whose buttons name the party" do
    forms = node.css(".dashboard__task--invitation form")

    expect(forms.map { |form| form["action"] }).to eq([ "/accept", "/decline" ])
    expect(forms.map { |form| form.at_css("button")["aria-label"] }).to eq(
      [ "Accepter l'invitation à Valmorne", "Refuser l'invitation à Valmorne" ]
    )
  end

  it "links « Créer votre fiche » and « Répondre à la séance »" do
    expect(node.at_css(".dashboard__task--sheet a[href='/sheet']").text).to eq("Créer votre fiche")
    expect(node.at_css(".dashboard__task--session a[href='/session']").text).to eq("Répondre à la séance")
  end

  it "relaunches a failed generation with a POST form" do
    form = node.at_css(".dashboard__task--failed form")

    expect(form["action"]).to eq("/retry")
    expect(form.at_css("button").text).to eq("Relancer")
  end

  it "shows the empty state without task" do
    empty = render_inline(described_class.new)

    expect(empty.at_css(".ds-state--empty").text).to include("Rien en attente")
    expect(empty.css(".dashboard__task")).to be_empty
  end

  it "rejects an unknown kind" do
    expect { task.new(kind: :rumour, party: "x", path: "/") }.to raise_error(ArgumentError)
  end
end
