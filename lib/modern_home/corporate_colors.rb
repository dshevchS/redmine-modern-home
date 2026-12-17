# frozen_string_literal: true

module ModernHome
  module CorporateColors
    DEFAULT_KEY = 'dunkelgruen'

    PALETTE = {
      'dunkelgruen' => {
        hex: '#00463c',
        rgb: '0, 70, 60',
        accent_hex: '#6db133',
        accent_rgb: '109, 177, 51',
        header_hover: 'rgb(244, 157, 18)',
        hero_kicker: '#6db133',
        hero_ring: 'rgba(109, 177, 51, 0.25)',
        label_key: :label_modern_home_color_dunkelgruen
      },
      'gruen' => {
        hex: '#6db133',
        rgb: '109, 177, 51',
        accent_hex: '#00463c',
        accent_rgb: '0, 70, 60',
        header_hover: '#00463c',
        hero_kicker: 'rgba(255, 255, 255, 0.92)',
        hero_ring: 'rgba(255, 255, 255, 0.22)',
        label_key: :label_modern_home_color_gruen
      },
      'blau' => {
        hex: '#007cc3',
        rgb: '0, 124, 195',
        accent_hex: '#6db133',
        accent_rgb: '109, 177, 51',
        header_hover: 'rgb(244, 157, 18)',
        hero_kicker: 'rgba(255, 255, 255, 0.9)',
        hero_ring: 'rgba(255, 255, 255, 0.2)',
        label_key: :label_modern_home_color_blau
      },
      'violett' => {
        hex: '#8e5399',
        rgb: '142, 83, 153',
        accent_hex: '#6db133',
        accent_rgb: '109, 177, 51',
        header_hover: 'rgb(244, 157, 18)',
        hero_kicker: 'rgba(255, 255, 255, 0.9)',
        hero_ring: 'rgba(255, 255, 255, 0.2)',
        label_key: :label_modern_home_color_violett
      },
      'orange' => {
        hex: '#f49d12',
        rgb: '244, 157, 18',
        accent_hex: '#00463c',
        accent_rgb: '0, 70, 60',
        header_hover: '#00463c',
        hero_kicker: 'rgba(255, 255, 255, 0.95)',
        hero_ring: 'rgba(255, 255, 255, 0.24)',
        label_key: :label_modern_home_color_orange
      },
      'rot' => {
        hex: '#e31c18',
        rgb: '227, 28, 24',
        accent_hex: '#00463c',
        accent_rgb: '0, 70, 60',
        header_hover: 'rgb(244, 157, 18)',
        hero_kicker: 'rgba(255, 255, 255, 0.9)',
        hero_ring: 'rgba(255, 255, 255, 0.2)',
        label_key: :label_modern_home_color_rot
      },
      'grau' => {
        hex: '#707173',
        rgb: '112, 113, 115',
        accent_hex: '#6db133',
        accent_rgb: '109, 177, 51',
        header_hover: 'rgb(244, 157, 18)',
        hero_kicker: 'rgba(255, 255, 255, 0.9)',
        hero_ring: 'rgba(255, 255, 255, 0.2)',
        label_key: :label_modern_home_color_grau
      },
      'anthrazit' => {
        hex: '#3e3e40',
        rgb: '62, 62, 64',
        accent_hex: '#6db133',
        accent_rgb: '109, 177, 51',
        header_hover: 'rgb(244, 157, 18)',
        hero_kicker: '#6db133',
        hero_ring: 'rgba(109, 177, 51, 0.25)',
        label_key: :label_modern_home_color_anthrazit
      }
    }.freeze

    module_function

    def valid_key?(key)
      PALETTE.key?(key.to_s)
    end

    def fetch(key)
      PALETTE[key.to_s] || PALETTE[DEFAULT_KEY]
    end

    def for_user(user)
      return PALETTE[DEFAULT_KEY] unless user&.logged?

      key = user.pref&.modern_home_main_color
      fetch(key)
    end

    def css_rules_for(entry)
      rgb = entry[:rgb]
      hex = entry[:hex]
      accent_hex = entry[:accent_hex]
      header_hover = entry[:header_hover]
      hero_kicker = entry[:hero_kicker]
      hero_ring = entry[:hero_ring]

      <<~CSS
        :root {
          --corporate-primary-rgb: #{rgb};
          --corporate-primary: #{hex};
          --corporate-accent: #{accent_hex};
          --corporate-soft: rgba(#{rgb}, 0.07);
          --corporate-shadow: 0 8px 24px rgba(#{rgb}, 0.08);
          --corporate-header-hover: #{header_hover};
          --color-current-marker: #{accent_hex};
          --user-main-color: #{hex};
          --user-main-color-rgb: #{rgb};
          --user-accent-color: #{accent_hex};
          --user-hero-kicker: #{hero_kicker};
          --user-hero-ring: #{hero_ring};
        }
        body:not([class*="theme-corporate_modern"]) #top-menu,
        body:not([class*="theme-corporate_modern"]) #header {
          background-color: #{hex};
        }
      CSS
    end
  end
end
