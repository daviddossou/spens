# frozen_string_literal: true

module Admin
  # Where a user came from, from their first-touch acquisition: [source key, campaign].
  # Sources: whatsapp, guide, meta, email, other, direct.
  module AcquisitionSource
    module_function

    KNOWN = { "whatsapp" => "whatsapp", "guide" => "guide", "facebook" => "meta", "fb" => "meta",
              "instagram" => "meta", "ig" => "meta", "meta" => "meta", "spens" => "email" }.freeze

    def call(user)
      acquisition = user.acquisition || {}
      utm_source = acquisition["utm_source"].to_s.downcase
      source =
        if KNOWN.key?(utm_source) then KNOWN[utm_source]
        elsif acquisition["guide_link"].present? then "guide"
        elsif acquisition["fbclid"].present? then "meta"
        elsif utm_source.present? then "other"
        else "direct"
        end
      [ source, acquisition["utm_campaign"].presence ]
    end
  end
end
