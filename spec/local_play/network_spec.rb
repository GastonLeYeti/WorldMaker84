require "spec_helper"
require_relative "../../lib/local_play/network"

RSpec.describe LocalPlay::Network do
  describe ".hosts" do
    it "uses WM84_PLAY_HOSTS when it is set, trimmed, lowercased and without duplicates" do
      env = { "WM84_PLAY_HOSTS" => " Salon-Mac.local, 192.168.1.20 ,salon-mac.local" }

      expect(described_class.hosts(env)).to eq(%w[salon-mac.local 192.168.1.20])
    end

    it "computes the .local name and the private addresses when WM84_PLAY_HOSTS is blank" do
      allow(described_class).to receive_messages(local_host_name: "salon-mac.local", private_addresses: %w[10.0.0.4])

      expect(described_class.hosts({ "WM84_PLAY_HOSTS" => "  " })).to eq(%w[salon-mac.local 10.0.0.4])
    end

    [ "example.com", "8.8.8.8", "172.32.0.1", "localhost", "127.0.0.1", "salon.local.example.com" ].each do |host|
      it "refuses #{host}, which is neither a .local name nor a private address" do
        expect { described_class.hosts({ "WM84_PLAY_HOSTS" => "salon.local,#{host}" }) }
          .to raise_error(LocalPlay::Network::Invalid, /WM84_PLAY_HOSTS.*#{Regexp.escape(host)}/)
      end
    end

    it "fails with a message naming WM84_PLAY_HOSTS when nothing can be detected" do
      allow(described_class).to receive_messages(local_host_name: nil, private_addresses: [])

      expect { described_class.hosts({}) }.to raise_error(LocalPlay::Network::Invalid, /WM84_PLAY_HOSTS/)
    end
  end

  describe ".allowed_host?" do
    it "accepts the three private IPv4 ranges" do
      expect(%w[10.1.2.3 172.16.0.1 172.31.255.254 192.168.0.10].map { |host| described_class.allowed_host?(host) }).to all(be(true))
    end

    it "refuses malformed addresses and names" do
      expect(%w[192.168.1 192.168.1.300 .local -bad.local].map { |host| described_class.allowed_host?(host) }).to all(be(false))
    end
  end

  describe ".local_host_name" do
    it "derives the .local name from the host name when the Bonjour name is unknown" do
      allow(described_class).to receive(:macos_local_host_name).and_return(nil)
      allow(Socket).to receive(:gethostname).and_return("Salon-Mac.home")

      expect(described_class.local_host_name).to eq("salon-mac.local")
    end
  end

  describe ".cable_origins" do
    it "accepts the allowed hosts over HTTP on any port, and nothing else" do
      origins = described_class.cable_origins(%w[salon.local 192.168.1.20])
      allowed = ->(origin) { origins.any? { |pattern| pattern.match?(origin) } }

      expect(%w[http://salon.local:8484 http://192.168.1.20:8484 http://salon.local].map(&allowed)).to all(be(true))
      expect(%w[https://evil.example http://192.168.1.200:8484 http://salon.local.evil.example:8484 http://localhost:8484].map(&allowed)).to all(be(false))
    end
  end
end
