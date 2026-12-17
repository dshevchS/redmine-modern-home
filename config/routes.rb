# frozen_string_literal: true

RedmineApp::Application.routes.draw do
  get 'modern_home/attachments/:id/pdf_page/:page',
      to: 'modern_home/pdf_pages#show',
      as: 'modern_home_pdf_page',
      constraints: { id: /\d+/, page: /\d+/ }
end
