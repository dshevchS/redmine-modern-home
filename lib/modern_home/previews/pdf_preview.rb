# frozen_string_literal: true

require 'fileutils'
require 'timeout'

module ModernHome
  module Previews
    module PdfPreview
      MAX_PAGES = 30
      RENDER_DPI = 130
      RENDER_TIMEOUT_SECONDS = 25

      module_function

      def cache_dir_for(attachment)
        digest = attachment.digest.presence || "att-#{attachment.id}-#{attachment.filesize}"
        Rails.root.join('tmp', 'thumbnails', 'modern_home_pdf', digest.to_s).to_s
      end

      def ensure_pages(attachment)
        return nil unless attachment&.is_pdf? && attachment.readable?
        return nil unless Redmine::Thumbnail.gs_available?
        return nil unless Redmine::Thumbnail.valid_pdf_magic?(attachment.diskfile)

        dir = cache_dir_for(attachment)
        done_marker = File.join(dir, '.done')

        unless File.exist?(done_marker)
          FileUtils.mkdir_p(dir)
          output_pattern = File.join(dir, 'page-%03d.png')
          args = [
            Redmine::Thumbnail::GS_BIN,
            '-dSAFER',
            '-dBATCH',
            '-dNOPAUSE',
            '-dQUIET',
            '-sDEVICE=png16m',
            "-r#{RENDER_DPI}",
            '-dFirstPage=1',
            "-dLastPage=#{MAX_PAGES}",
            '-dTextAlphaBits=4',
            '-dGraphicsAlphaBits=4',
            "-sOutputFile=#{output_pattern}",
            attachment.diskfile
          ]

          pid = nil
          begin
            Timeout.timeout(RENDER_TIMEOUT_SECONDS) do
              pid = Process.spawn(*args, err: File::NULL, out: File::NULL)
              _, status = Process.wait2(pid)
              return nil unless status.success?
            end
          rescue Timeout::Error
            if pid
              Process.kill('KILL', pid) rescue nil
              Process.detach(pid) rescue nil
            end
            return nil
          end

          File.write(done_marker, Time.now.to_i.to_s) if Dir.glob(File.join(dir, 'page-*.png')).any?
        end

        count = Dir.glob(File.join(dir, 'page-*.png')).size
        count > 0 ? { page_count: count, truncated: count >= MAX_PAGES } : nil
      rescue StandardError => e
        Rails.logger&.warn("[ModernHome::PdfPreview] Failed for #{attachment&.filename}: #{e.class}: #{e.message}")
        nil
      end

      def page_path(attachment, page)
        return nil if page < 1 || page > MAX_PAGES

        info = ensure_pages(attachment)
        return nil unless info && page <= info[:page_count]

        path = File.join(cache_dir_for(attachment), format('page-%03d.png', page))
        File.exist?(path) ? path : nil
      end
    end
  end
end
