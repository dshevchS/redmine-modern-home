# frozen_string_literal: true

require 'date'
require 'erb'
require 'nokogiri'

module ModernHome
  module Previews
    module OfficePreview
      MAX_ROWS = 200
      MAX_COLS = 40
      EXCEL_DATE_FMT_IDS = [14, 15, 16, 17, 18, 19, 20, 21, 22, 27, 30, 36, 45, 46, 47, 50, 57].freeze

      module_function

      def from_xlsx(path)
        zip = ZipReader.new(path)
        return nil unless zip.exist?('xl/workbook.xml')

        shared_strings = parse_xlsx_shared_strings(zip)
        date_styles = parse_xlsx_date_styles(zip)
        sheet_defs = parse_xlsx_sheets(zip)
        return nil if sheet_defs.empty?

        sheets = sheet_defs.first(15).filter_map do |sdef|
          xml_raw = zip.read(sdef[:target])
          next unless xml_raw

          parse_xlsx_worksheet(sdef[:name], xml_raw, shared_strings, date_styles)
        end
        return nil if sheets.empty?

        { kind: :spreadsheet, sheets: sheets }
      end

      def from_ods(path)
        zip = ZipReader.new(path)
        xml_raw = zip.read('content.xml')
        return nil unless xml_raw

        doc = Nokogiri::XML(xml_raw) { |cfg| cfg.nonet.noblanks }
        sheets = doc.xpath('//*[local-name()="table"]').first(15).filter_map do |tbl|
          name = attr_local(tbl, 'name').presence || 'Tabelle'
          rows = []
          truncated = false
          max_col_seen = 0

          tbl.xpath('./*[local-name()="table-row"]').each do |tr|
            if rows.length >= MAX_ROWS
              truncated = true
              break
            end

            row_vals = []
            tr.xpath('./*[local-name()="table-cell" or local-name()="covered-table-cell"]').each do |tc|
              repeat = (attr_local(tc, 'number-columns-repeated') || '1').to_i.clamp(1, MAX_COLS)
              text = tc.xpath('.//*[local-name()="p"]').map(&:text).join("\n").strip
              repeat.times do
                break if row_vals.length >= MAX_COLS

                row_vals << text
              end
              break if row_vals.length >= MAX_COLS
            end

            # Trim trailing empty cells
            row_vals.pop while row_vals.any? && row_vals.last.blank?
            max_col_seen = [max_col_seen, row_vals.length].max
            rows << row_vals
          end

          rows.pop while rows.any? && rows.last.empty?
          col_count = [max_col_seen, 1].max
          rows.each { |r| r.fill('', r.length...col_count) }
          { name: name, col_count: col_count, rows: rows, truncated: truncated }
        end
        return nil if sheets.empty?

        { kind: :spreadsheet, sheets: sheets }
      end

      def from_docx(path)
        zip = ZipReader.new(path)
        xml_raw = zip.read('word/document.xml')
        return nil unless xml_raw

        rels = parse_relationships(zip, 'word/_rels/document.xml.rels', base_dir: 'word')
        doc = Nokogiri::XML(xml_raw) { |cfg| cfg.nonet }
        body = doc.at_xpath('//*[local-name()="body"]')
        return nil unless body

        html_parts = []
        list_items = []
        flush_list = lambda do
          if list_items.any?
            html_parts << "<ul>#{list_items.join}</ul>"
            list_items.clear
          end
        end

        body.element_children.each do |node|
          case node.name
          when 'p'
            p_data = render_docx_paragraph(node, zip, rels)
            if p_data[:is_list]
              list_items << "<li>#{p_data[:html]}</li>" unless p_data[:html].blank?
            else
              flush_list.call
              next if p_data[:html].blank?

              tag = p_data[:heading_tag] || 'p'
              html_parts << "<#{tag}>#{p_data[:html]}</#{tag}>"
            end
          when 'tbl'
            flush_list.call
            tbl_html = render_docx_table(node, zip, rels)
            html_parts << tbl_html if tbl_html.present?
          end
        end
        flush_list.call

        return nil if html_parts.empty?

        { kind: :document, html: html_parts.join("\n") }
      end

      def from_odt(path)
        zip = ZipReader.new(path)
        xml_raw = zip.read('content.xml')
        return nil unless xml_raw

        doc = Nokogiri::XML(xml_raw) { |cfg| cfg.nonet }
        office_text = doc.at_xpath('//*[local-name()="body"]/*[local-name()="text"]')
        return nil unless office_text

        html_parts = render_odt_nodes(office_text.element_children)
        return nil if html_parts.empty?

        { kind: :document, html: html_parts.join("\n") }
      end

      def from_pptx(path)
        zip = ZipReader.new(path)
        slide_entries = zip.entry_names
          .grep(%r{\Appt/slides/slide(\d+)\.xml\z})
          .sort_by { |name| name[/slide(\d+)\.xml\z/, 1].to_i }
        return nil if slide_entries.empty?

        slides = slide_entries.first(50).each_with_index.filter_map do |entry_name, idx|
          xml_raw = zip.read(entry_name)
          next unless xml_raw

          doc = Nokogiri::XML(xml_raw) { |cfg| cfg.nonet }
          paragraphs = doc.xpath('//*[local-name()="txBody"]/*[local-name()="p"]').filter_map do |p|
            txt = p.xpath('.//*[local-name()="t"]').map(&:text).join.strip
            txt.presence
          end
          { number: idx + 1, title: paragraphs.first, lines: paragraphs.drop(1) }
        end
        return nil if slides.empty?

        { kind: :presentation, slides: slides }
      end

      def col_letter(idx)
        s = +''
        n = idx + 1
        while n > 0
          n -= 1
          s.prepend((65 + (n % 26)).chr)
          n /= 26
        end
        s
      end

      def parse_xlsx_shared_strings(zip)
        raw = zip.read('xl/sharedStrings.xml')
        return [] unless raw

        doc = Nokogiri::XML(raw) { |cfg| cfg.nonet }
        doc.xpath('//*[local-name()="si"]').map do |si|
          si.xpath('.//*[local-name()="t"]').map(&:text).join
        end
      end

      def parse_xlsx_date_styles(zip)
        raw = zip.read('xl/styles.xml')
        return {} unless raw

        doc = Nokogiri::XML(raw) { |cfg| cfg.nonet }
        custom_date_fmts = {}
        doc.xpath('//*[local-name()="numFmts"]/*[local-name()="numFmt"]').each do |nf|
          id = nf['numFmtId'].to_i
          code = nf['formatCode'].to_s.gsub(/"[^"]*"/, '').gsub(/\\./, '')
          if code =~ /[dy]/i && code !~ /[#0]\.[#0]/
            custom_date_fmts[id] = true
          end
        end

        date_xf_indices = {}
        doc.xpath('//*[local-name()="cellXfs"]/*[local-name()="xf"]').each_with_index do |xf, idx|
          fmt_id = xf['numFmtId'].to_i
          if EXCEL_DATE_FMT_IDS.include?(fmt_id) || custom_date_fmts[fmt_id]
            date_xf_indices[idx] = true
          end
        end
        date_xf_indices
      end

      def parse_xlsx_sheets(zip)
        wb_raw = zip.read('xl/workbook.xml')
        return [] unless wb_raw

        rels = parse_relationships(zip, 'xl/_rels/workbook.xml.rels', base_dir: 'xl')
        wb = Nokogiri::XML(wb_raw) { |cfg| cfg.nonet }
        wb.xpath('//*[local-name()="sheets"]/*[local-name()="sheet"]').each_with_index.filter_map do |sh, idx|
          name = sh['name'].presence || "Sheet #{idx + 1}"
          rid = attr_local(sh, 'id')
          target = rels[rid] || "xl/worksheets/sheet#{idx + 1}.xml"
          target = "xl/#{target}" unless target.start_with?('xl/')
          next unless zip.exist?(target)

          { name: name, target: target }
        end
      end

      def parse_xlsx_worksheet(name, xml_raw, shared_strings, date_styles)
        doc = Nokogiri::XML(xml_raw) { |cfg| cfg.nonet }
        rows = []
        truncated = false
        max_col_seen = 0

        doc.xpath('//*[local-name()="sheetData"]/*[local-name()="row"]').each do |row_node|
          if rows.length >= MAX_ROWS
            truncated = true
            break
          end

          row_vals = []
          next_col = 0
          row_node.xpath('./*[local-name()="c"]').each do |c|
            ref = c['r'].to_s
            col_idx = ref.present? ? excel_col_to_index(ref) : next_col
            break if col_idx >= MAX_COLS

            while row_vals.length < col_idx
              row_vals << ''
            end

            val = format_xlsx_cell(c, shared_strings, date_styles)
            row_vals[col_idx] = val
            next_col = col_idx + 1
          end

          row_vals.pop while row_vals.any? && row_vals.last.blank?
          max_col_seen = [max_col_seen, row_vals.length].max
          rows << row_vals
        end

        rows.pop while rows.any? && rows.last.empty?
        col_count = [max_col_seen, 1].max
        rows.each { |r| r.fill('', r.length...col_count) }
        { name: name, col_count: col_count, rows: rows, truncated: truncated }
      end

      def format_xlsx_cell(cell, shared_strings, date_styles)
        ctype = cell['t']
        style_idx = cell['s']&.to_i

        case ctype
        when 's'
          idx = cell.at_xpath('./*[local-name()="v"]')&.text.to_i
          shared_strings[idx].to_s
        when 'inlineStr'
          cell.xpath('.//*[local-name()="t"]').map(&:text).join
        when 'b'
          cell.at_xpath('./*[local-name()="v"]')&.text == '1' ? 'TRUE' : 'FALSE'
        when 'str', 'e'
          cell.at_xpath('./*[local-name()="v"]')&.text.to_s
        else
          raw = cell.at_xpath('./*[local-name()="v"]')&.text.to_s
          return '' if raw.blank?

          if style_idx && date_styles[style_idx] && raw =~ /\A-?\d+(?:\.\d+)?\z/
            serial = raw.to_f
            if serial >= 1 && serial < 295_8465
              # Excel 1900 leap-year offset: base 1899-12-30
              base = Date.new(1899, 12, 30) + serial.floor
              frac = serial - serial.floor
              if frac > 0.0001
                secs = (frac * 86_400).round
                return format('%s %02d:%02d', base.strftime('%Y-%m-%d'), (secs / 3600) % 24, (secs % 3600) / 60)
              end
              return base.strftime('%Y-%m-%d')
            end
          end

          if raw =~ /\A-?\d+\.\d+\z/ && raw.include?('E') == false
            num = raw.to_f
            (num - num.round(6)).abs < 1e-9 ? num.round(6).to_s.sub(/\.0\z/, '') : raw
          else
            raw
          end
        end
      end

      def excel_col_to_index(ref)
        letters = ref[/\A[A-Za-z]+/]
        return 0 unless letters

        idx = 0
        letters.upcase.each_byte { |b| idx = idx * 26 + (b - 64) }
        [idx - 1, 0].max
      end

      def parse_relationships(zip, rels_path, base_dir:)
        raw = zip.read(rels_path)
        return {} unless raw

        doc = Nokogiri::XML(raw) { |cfg| cfg.nonet }
        map = {}
        doc.xpath('//*[local-name()="Relationship"]').each do |rel|
          id = rel['Id']
          target = rel['Target'].to_s
          next unless id && target.present?

          if rel['TargetMode'].to_s.casecmp?('External')
            map[id] = target
          else
            clean = target.sub(%r{\A/+}, '')
            clean = "#{base_dir}/#{clean}" unless clean.start_with?("#{base_dir}/")
            map[id] = clean
          end
        end
        map
      end

      def render_docx_paragraph(p_node, zip, rels)
        style_val = p_node.at_xpath('./*[local-name()="pPr"]/*[local-name()="pStyle"]')&.[]('w:val') ||
                    attr_local(p_node.at_xpath('./*[local-name()="pPr"]/*[local-name()="pStyle"]'), 'val')
        is_list = p_node.at_xpath('./*[local-name()="pPr"]/*[local-name()="numPr"]').present?

        heading_tag =
          case style_val.to_s
          when /\A(?:Heading|berschrift|Titre)\s*([1-4])/i
            "h#{$1.to_i.clamp(2, 4)}"
          when /\A(?:Title|Titel)\z/i
            'h2'
          end

        chunks = p_node.element_children.filter_map do |child|
          case child.name
          when 'r'
            render_docx_run(child, zip, rels)
          when 'hyperlink'
            rid = attr_local(child, 'id')
            href = rels[rid]
            inner = child.xpath('./*[local-name()="r"]').filter_map { |r| render_docx_run(r, zip, rels) }.join
            if href.present? && href =~ /\A(?:https?:|mailto:)/i && inner.present?
              %(<a href="#{ERB::Util.html_escape(href)}" target="_blank" rel="noopener noreferrer">#{inner}</a>)
            else
              inner
            end
          end
        end

        { html: chunks.join.strip, heading_tag: heading_tag, is_list: is_list }
      end

      def render_docx_run(r_node, zip, rels)
        parts = []
        r_node.element_children.each do |c|
          case c.name
          when 't'
            parts << ERB::Util.html_escape(c.text)
          when 'tab'
            parts << '&emsp;'
          when 'br', 'cr'
            parts << '<br>'
          when 'drawing', 'pict'
            blip = c.at_xpath('.//*[local-name()="blip"]')
            embed_id = attr_local(blip, 'embed')
            img_path = embed_id ? rels[embed_id] : nil
            if img_path && img_path =~ /\.(png|jpe?g|gif|webp)\z/i
              ext = $1.downcase == 'jpg' ? 'jpeg' : $1.downcase
              raw_img = zip.read(img_path, max_bytes: 2 * 1024 * 1024)
              if raw_img
                parts << %(<img src="data:image/#{ext};base64,#{[raw_img].pack('m0')}" alt="" style="max-width:100%;height:auto;">)
              end
            end
          end
        end

        html = parts.join
        return nil if html.blank?

        rpr = r_node.at_xpath('./*[local-name()="rPr"]')
        if rpr
          bold = rpr.at_xpath('./*[local-name()="b"]')
          italic = rpr.at_xpath('./*[local-name()="i"]')
          underline = rpr.at_xpath('./*[local-name()="u"]')
          html = "<strong>#{html}</strong>" if bold && attr_local(bold, 'val') != '0' && attr_local(bold, 'val') != 'false'
          html = "<em>#{html}</em>" if italic && attr_local(italic, 'val') != '0' && attr_local(italic, 'val') != 'false'
          html = "<u>#{html}</u>" if underline && attr_local(underline, 'val') != 'none'
        end
        html
      end

      def render_docx_table(tbl_node, zip, rels)
        rows_html = tbl_node.xpath('./*[local-name()="tr"]').first(MAX_ROWS).map do |tr|
          cells_html = tr.xpath('./*[local-name()="tc"]').first(MAX_COLS).map do |tc|
            span_node = tc.at_xpath('./*[local-name()="tcPr"]/*[local-name()="gridSpan"]')
            colspan = attr_local(span_node, 'val').to_i
            span_attr = colspan > 1 ? %( colspan="#{colspan.clamp(2, MAX_COLS)}") : ''
            inner = tc.xpath('./*[local-name()="p"]').filter_map { |p| render_docx_paragraph(p, zip, rels)[:html].presence }.join('<br>')
            "<td#{span_attr}>#{inner}</td>"
          end.join
          "<tr>#{cells_html}</tr>"
        end
        return nil if rows_html.empty?

        %(<table class="list modern-home-doc-table"><tbody>#{rows_html.join}</tbody></table>)
      end

      def render_odt_nodes(nodes)
        nodes.filter_map do |node|
          case node.name
          when 'h'
            lvl = (attr_local(node, 'outline-level') || '2').to_i.clamp(2, 4)
            txt = ERB::Util.html_escape(node.text.strip)
            txt.present? ? "<h#{lvl}>#{txt}</h#{lvl}>" : nil
          when 'p'
            txt = ERB::Util.html_escape(node.text.strip)
            txt.present? ? "<p>#{txt}</p>" : nil
          when 'list'
            items = node.xpath('./*[local-name()="list-item"]').filter_map do |li|
              t = ERB::Util.html_escape(li.text.strip)
              t.present? ? "<li>#{t}</li>" : nil
            end
            items.any? ? "<ul>#{items.join}</ul>" : nil
          when 'table'
            rows = node.xpath('./*[local-name()="table-row"]').first(MAX_ROWS).map do |tr|
              cells = tr.xpath('./*[local-name()="table-cell"]').first(MAX_COLS).map do |tc|
                "<td>#{ERB::Util.html_escape(tc.text.strip)}</td>"
              end.join
              "<tr>#{cells}</tr>"
            end
            rows.any? ? %(<table class="list modern-home-doc-table"><tbody>#{rows.join}</tbody></table>) : nil
          end
        end
      end

      def attr_local(node, local_name)
        return nil unless node

        attr = node.attribute_nodes.find { |a| a.name == local_name || a.name.end_with?(":#{local_name}") }
        attr&.value
      end
    end
  end
end
