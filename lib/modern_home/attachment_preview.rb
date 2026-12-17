# frozen_string_literal: true

require 'csv'

module ModernHome
  module AttachmentPreview
    MAX_PREVIEW_FILE_SIZE = 25 * 1024 * 1024
    LARGE_TEXT_SLICE_BYTES = 512 * 1024

    module_function

    def build(attachment)
      return nil unless attachment&.readable?

      path = attachment.diskfile
      return nil unless path && File.exist?(path)

      size = File.size(path)
      return nil if size <= 0 || size > MAX_PREVIEW_FILE_SIZE

      ext = File.extname(attachment.filename.to_s).downcase

      case ext
      when '.msg'
        Previews::EmailPreview.from_msg(path)
      when '.eml'
        Previews::EmailPreview.from_eml(path)
      when '.xlsx'
        Previews::OfficePreview.from_xlsx(path)
      when '.ods'
        Previews::OfficePreview.from_ods(path)
      when '.docx'
        Previews::OfficePreview.from_docx(path)
      when '.odt'
        Previews::OfficePreview.from_odt(path)
      when '.pptx'
        Previews::OfficePreview.from_pptx(path)
      when '.csv', '.tsv'
        preview_csv(path, col_sep: ext == '.tsv' ? "\t" : nil)
      else
        preview_large_text(attachment, path, size)
      end
    rescue StandardError => e
      Rails.logger&.warn("[ModernHome::AttachmentPreview] Preview failed for #{attachment&.filename}: #{e.class}: #{e.message}")
      nil
    end

    def preview_csv(path, col_sep: nil)
      raw = File.binread(path, LARGE_TEXT_SLICE_BYTES)
      truncated_bytes = File.size(path) > LARGE_TEXT_SLICE_BYTES
      text = to_utf8(raw)
      sep = col_sep || detect_csv_separator(text)

      rows = []
      max_cols = 0
      truncated_rows = false
      CSV.new(text, col_sep: sep, liberal_parsing: true).each do |row|
        if rows.length >= Previews::OfficePreview::MAX_ROWS
          truncated_rows = true
          break
        end
        vals = row.first(Previews::OfficePreview::MAX_COLS).map(&:to_s)
        max_cols = [max_cols, vals.length].max
        rows << vals
      end
      return nil if rows.empty?

      col_count = [max_cols, 1].max
      rows.each { |r| r.fill('', r.length...col_count) }
      {
        kind: :spreadsheet,
        sheets: [{
          name: File.basename(path),
          col_count: col_count,
          rows: rows,
          truncated: truncated_bytes || truncated_rows
        }]
      }
    end

    def preview_large_text(attachment, path, size)
      return nil unless attachment.is_text?

      raw = File.binread(path, LARGE_TEXT_SLICE_BYTES)
      {
        kind: :large_text,
        text: to_utf8(raw),
        truncated: size > LARGE_TEXT_SLICE_BYTES
      }
    end

    def detect_csv_separator(text)
      first_line = text.lines.first.to_s
      counts = { ';' => first_line.count(';'), ',' => first_line.count(','), "\t" => first_line.count("\t") }
      best = counts.max_by { |_k, v| v }
      best && best[1] > 0 ? best[0] : ','
    end

    def to_utf8(raw)
      if raw.byteslice(0, 3) == "\xEF\xBB\xBF".b
        raw = raw.byteslice(3..)
      elsif raw.byteslice(0, 2) == "\xFF\xFE".b
        return raw.byteslice(2..).force_encoding('UTF-16LE').encode('UTF-8', invalid: :replace, undef: :replace)
      end

      utf8 = raw.dup.force_encoding('UTF-8')
      return utf8 if utf8.valid_encoding?

      raw.force_encoding('Windows-1252').encode('UTF-8', invalid: :replace, undef: :replace)
    end
  end
end
