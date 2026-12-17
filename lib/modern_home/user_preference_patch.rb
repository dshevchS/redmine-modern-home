# frozen_string_literal: true

module ModernHome
  module UserPreferencePatch
    def self.included(base)
      base.safe_attributes 'modern_home_main_color'
    end

    def modern_home_main_color
      value = self[:modern_home_main_color].to_s
      ModernHome::CorporateColors.valid_key?(value) ? value : ModernHome::CorporateColors::DEFAULT_KEY
    end

    def modern_home_main_color=(value)
      key = value.to_s
      self[:modern_home_main_color] =
        if ModernHome::CorporateColors.valid_key?(key)
          key
        else
          ModernHome::CorporateColors::DEFAULT_KEY
        end
    end
  end
end
