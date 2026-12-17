# frozen_string_literal: true

module ModernHome
  class PdfPagesController < ::AttachmentsController
    before_action :find_attachment, :file_readable, :read_authorize, only: [:show]

    def show
      unless @attachment.is_pdf?
        head :not_found
        return
      end

      page = params[:page].to_i
      img_path = ModernHome::Previews::PdfPreview.page_path(@attachment, page)
      if img_path && File.exist?(img_path)
        if stale?(etag: "#{@attachment.digest}-pdf-p#{page}-v1", template: false)
          send_file img_path,
                    filename: "page-#{page}.png",
                    type: 'image/png',
                    disposition: 'inline'
        end
      else
        head :not_found
      end
    end
  end
end
