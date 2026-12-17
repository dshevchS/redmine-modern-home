# frozen_string_literal: true

module ModernHome
  module Previews
    class MsgReader
      OLE_MAGIC = "\xD0\xCF\x11\xE0\xA1\xB1\x1A\xE1".b
      FREESECT   = 0xFFFFFFFF
      ENDOFCHAIN = 0xFFFFFFFE
      FATSECT    = 0xFFFFFFFD
      DIFSECT    = 0xFFFFFFFC
      NOSTREAM   = 0xFFFFFFFF

      RTF_PREBUF = (
        "{\\rtf1\\ansi\\mac\\deff0\\deftab720{\\fonttbl;}{\\f0\\fnil \\froman \\fswiss " \
        "\\fmodern \\fscript \\fdecor MS Sans SerifSymbolArialTimes New RomanCourier" \
        "{\\colortbl\\red0\\green0\\blue0\r\n\\par \\pard\\plain\\f0\\fs20\\b\\i\\u\\tab\\tx"
      ).b

      DirNode = Struct.new(:id, :name, :type, :left_id, :right_id, :child_id, :start_sect, :size, keyword_init: true)

      def self.parse(path)
        new(path).parse
      end

      def initialize(path)
        @data = File.binread(path)
      end

      def parse
        return nil unless @data.bytesize >= 512 && @data.byteslice(0, 8) == OLE_MAGIC

        major_ver = u16(@data, 26)
        sect_shift = u16(@data, 30)
        mini_shift = u16(@data, 32)
        return nil unless [9, 12].include?(sect_shift) && mini_shift == 6

        @sect_size = 1 << sect_shift
        @mini_size = 1 << mini_shift
        @is_v4 = (major_ver == 4)

        first_dir_sect = u32(@data, 48)
        @mini_cutoff = u32(@data, 56)
        first_minifat_sect = u32(@data, 60)
        num_minifat_sects = u32(@data, 64)
        first_difat_sect = u32(@data, 68)
        num_difat_sects = u32(@data, 72)

        build_fat(first_difat_sect, num_difat_sects)
        dir_bytes = read_sector_chain(first_dir_sect, max_bytes: 4 * 1024 * 1024)
        nodes = parse_directory(dir_bytes)
        return nil if nodes.empty?

        root = nodes[0]
        @mini_stream = root ? read_sector_chain(root.start_sect, exact_size: root.size, max_bytes: 16 * 1024 * 1024) : ''.b
        @minifat = build_minifat(first_minifat_sect, num_minifat_sects)

        tree = build_hierarchy(nodes, root&.child_id)
        extract_message(tree)
      end

      private

      def u16(buf, off)
        buf.byteslice(off, 2).unpack1('v')
      end

      def u32(buf, off)
        buf.byteslice(off, 4).unpack1('V')
      end

      def u64(buf, off)
        buf.byteslice(off, 8).unpack1('Q<')
      end

      def sector_offset(sect_id)
        (sect_id + 1) * @sect_size
      end

      def read_sector(sect_id)
        off = sector_offset(sect_id)
        return nil if off < 0 || off + @sect_size > @data.bytesize

        @data.byteslice(off, @sect_size)
      end

      def build_fat(first_difat_sect, num_difat_sects)
        difat = @data.byteslice(76, 436).unpack('V109').reject { |s| s == FREESECT || s == ENDOFCHAIN }
        curr = first_difat_sect
        visited = {}
        num_difat_sects.times do
          break if curr >= DIFSECT || visited[curr]

          visited[curr] = true
          sec = read_sector(curr)
          break unless sec

          entries = sec.unpack("V#{@sect_size / 4}")
          curr = entries.pop
          entries.each { |s| difat << s unless s == FREESECT || s == ENDOFCHAIN }
        end

        @fat = []
        difat.each do |fat_sect|
          sec = read_sector(fat_sect)
          next unless sec

          @fat.concat(sec.unpack("V#{@sect_size / 4}"))
        end
      end

      def build_minifat(first_sect, count)
        return [] if count == 0 || first_sect >= DIFSECT

        raw = read_sector_chain(first_sect, max_bytes: 2 * 1024 * 1024)
        raw.unpack("V#{raw.bytesize / 4}")
      end

      def read_sector_chain(start_sect, exact_size: nil, max_bytes: 16 * 1024 * 1024)
        return ''.b if start_sect.nil? || start_sect >= DIFSECT

        out = +''.b
        curr = start_sect
        visited = {}
        while curr < DIFSECT && !visited[curr]
          visited[curr] = true
          sec = read_sector(curr)
          break unless sec

          out << sec
          break if out.bytesize >= max_bytes
          break if exact_size && out.bytesize >= exact_size

          curr = @fat[curr] || ENDOFCHAIN
        end
        exact_size ? out.byteslice(0, exact_size) : out
      end

      def read_stream(node, max_bytes: 8 * 1024 * 1024)
        return ''.b if node.nil? || node.size <= 0

        target_size = [node.size, max_bytes].min
        if node.size < @mini_cutoff && node.type != 5
          out = +''.b
          curr = node.start_sect
          visited = {}
          while curr < DIFSECT && !visited[curr]
            visited[curr] = true
            off = curr * @mini_size
            break if off + @mini_size > @mini_stream.bytesize

            out << @mini_stream.byteslice(off, @mini_size)
            break if out.bytesize >= target_size

            curr = @minifat[curr] || ENDOFCHAIN
          end
          out.byteslice(0, target_size) || ''.b
        else
          read_sector_chain(node.start_sect, exact_size: target_size, max_bytes: max_bytes)
        end
      end

      def parse_directory(dir_bytes)
        count = dir_bytes.bytesize / 128
        nodes = []
        count.times do |idx|
          entry = dir_bytes.byteslice(idx * 128, 128)
          name_bytes_len = u16(entry, 64)
          type = entry.getbyte(66)
          if type == 0 || name_bytes_len == 0
            nodes << nil
            next
          end

          raw_name = entry.byteslice(0, [name_bytes_len - 2, 0].max)
          name = raw_name.force_encoding('UTF-16LE').encode('UTF-8', invalid: :replace, undef: :replace)
          left_id = u32(entry, 68)
          right_id = u32(entry, 72)
          child_id = u32(entry, 76)
          start_sect = u32(entry, 116)
          size = @is_v4 ? u64(entry, 120) : u32(entry, 120)

          nodes << DirNode.new(
            id: idx, name: name, type: type,
            left_id: left_id, right_id: right_id, child_id: child_id,
            start_sect: start_sect, size: size
          )
        end
        nodes
      end

      def collect_siblings(nodes, start_id, visited = {})
        return [] if start_id.nil? || start_id == NOSTREAM || visited[start_id]

        node = nodes[start_id]
        return [] unless node

        visited[start_id] = true
        collect_siblings(nodes, node.left_id, visited) +
          [node] +
          collect_siblings(nodes, node.right_id, visited)
      end

      def build_hierarchy(nodes, child_id, depth = 0)
        return { streams: {}, storages: {} } if depth > 6

        streams = {}
        storages = {}
        collect_siblings(nodes, child_id).each do |node|
          if node.type == 1
            storages[node.name] = build_hierarchy(nodes, node.child_id, depth + 1)
          elsif node.type == 2
            streams[node.name.downcase] = node
          end
        end
        { streams: streams, storages: storages }
      end

      def mapi_prop(streams, tag_hex, max_bytes: 4 * 1024 * 1024)
        tag = tag_hex.downcase
        if (uni = streams["__substg1.0_#{tag}001f"])
          raw = read_stream(uni, max_bytes: max_bytes)
          return raw.force_encoding('UTF-16LE').encode('UTF-8', invalid: :replace, undef: :replace).sub(/\0+\z/, '')
        end
        if (ansi = streams["__substg1.0_#{tag}001e"])
          raw = read_stream(ansi, max_bytes: max_bytes)
          str = raw.dup.force_encoding('UTF-8')
          str = raw.dup.force_encoding('Windows-1252').encode('UTF-8', invalid: :replace, undef: :replace) unless str.valid_encoding?
          return str.sub(/\0+\z/, '')
        end
        if (bin = streams["__substg1.0_#{tag}0102"])
          return read_stream(bin, max_bytes: max_bytes)
        end
        nil
      end

      def extract_root_systime(streams)
        prop_node = streams['__properties_version1.0']
        return nil unless prop_node

        raw = read_stream(prop_node, max_bytes: 65_536)
        return nil if raw.bytesize < 32 + 16

        # Root __properties_version1.0 has a 32-byte header, followed by 16-byte property entries
        pos = 32
        submit_time = nil
        delivery_time = nil
        while pos + 16 <= raw.bytesize
          prop_type = u16(raw, pos)
          prop_id = u16(raw, pos + 2)
          if prop_type == 0x0040 && [0x0039, 0x0E06, 0x3007].include?(prop_id)
            ft = u64(raw, pos + 8)
            unix = (ft / 10_000_000) - 11_644_473_600
            if unix > 0 && unix < 4_102_444_800
              t = Time.at(unix).utc
              submit_time = t if prop_id == 0x0039
              delivery_time ||= t
            end
          end
          pos += 16
        end
        submit_time || delivery_time
      end

      def extract_message(tree)
        streams = tree[:streams]
        storages = tree[:storages]

        subject = mapi_prop(streams, '0037')
        sender_name = mapi_prop(streams, '0C1A') || mapi_prop(streams, '0042')
        sender_email = mapi_prop(streams, '5D01') || mapi_prop(streams, '0C1F') || mapi_prop(streams, '0065')
        sender_email = nil if sender_email && !sender_email.include?('@')

        from =
          if sender_name.present? && sender_email.present? && !sender_name.include?(sender_email)
            "#{sender_name} <#{sender_email}>"
          else
            sender_name.presence || sender_email.presence
          end

        display_to = mapi_prop(streams, '0E04')
        display_cc = mapi_prop(streams, '0E03')
        headers_raw = mapi_prop(streams, '007D')
        date = extract_root_systime(streams)

        if headers_raw.present?
          from ||= headers_raw[/^From:\s*(.+)$/i, 1]&.strip
          display_to = headers_raw[/^To:\s*(.+)$/i, 1]&.strip if display_to.blank?
          display_cc = headers_raw[/^Cc:\s*(.+)$/i, 1]&.strip if display_cc.blank?
          subject = headers_raw[/^Subject:\s*(.+)$/i, 1]&.strip if subject.blank?
          if date.nil? && (date_hdr = headers_raw[/^Date:\s*(.+)$/i, 1])
            date = Time.parse(date_hdr) rescue nil
          end
        end

        if display_to.blank? || display_cc.blank?
          to_list = []
          cc_list = []
          storages.keys.sort.grep(/\A__recip_version1\.0_#/i).each do |rkey|
            rs = storages[rkey][:streams]
            rname = mapi_prop(rs, '3001')
            remail = mapi_prop(rs, '39FE') || mapi_prop(rs, '3003')
            remail = nil if remail && !remail.include?('@')
            label = (rname.present? && remail.present? && rname != remail) ? "#{rname} <#{remail}>" : (rname.presence || remail.presence)
            next unless label

            rtype = read_recip_type(rs)
            if rtype == 2
              cc_list << label
            else
              to_list << label
            end
          end
          display_to = to_list.join(', ') if display_to.blank? && to_list.any?
          display_cc = cc_list.join(', ') if display_cc.blank? && cc_list.any?
        end

        inline_cids = {}
        attachments = []
        storages.keys.sort.grep(/\A__attach_version1\.0_#/i).each do |akey|
          as = storages[akey][:streams]
          fname = mapi_prop(as, '3707') || mapi_prop(as, '3704') || 'attachment'
          mime = mapi_prop(as, '370E').to_s.strip
          cid = mapi_prop(as, '3712').to_s.strip.gsub(/\A<|>\z/, '')
          data_node = as['__substg1.0_37010102']
          fsize = data_node ? data_node.size : 0

          if cid.present? && data_node && fsize > 0 && fsize <= 2 * 1024 * 1024 && mime.start_with?('image/')
            raw_img = read_stream(data_node, max_bytes: 2 * 1024 * 1024)
            inline_cids[cid] = "data:#{mime};base64,#{[raw_img].pack('m0')}"
          else
            attachments << { filename: fname, size: fsize }
          end
        end

        html_body = extract_html_body(streams)
        text_body = mapi_prop(streams, '1000', max_bytes: 2 * 1024 * 1024)

        if html_body.blank? && text_body.blank? && (rtf_comp = mapi_prop(streams, '1009', max_bytes: 4 * 1024 * 1024))
          rtf = decompress_rtf(rtf_comp)
          text_body = rtf_to_text(rtf) if rtf.present?
        end

        {
          subject: subject,
          from: from,
          to: display_to,
          cc: display_cc,
          date: date,
          html_body: html_body,
          text_body: text_body,
          inline_cids: inline_cids,
          attachments: attachments
        }
      end

      def read_recip_type(streams)
        prop_node = streams['__properties_version1.0']
        return 1 unless prop_node

        raw = read_stream(prop_node, max_bytes: 16_384)
        # Recipient __properties_version1.0 has an 8-byte header
        pos = 8
        while pos + 16 <= raw.bytesize
          ptype = u16(raw, pos)
          pid = u16(raw, pos + 2)
          return u32(raw, pos + 8) if pid == 0x0C15 && ptype == 0x0003

          pos += 16
        end
        1
      end

      def extract_html_body(streams)
        if (uni = streams['__substg1.0_1013001f'])
          return read_stream(uni, max_bytes: 3 * 1024 * 1024).force_encoding('UTF-16LE').encode('UTF-8', invalid: :replace, undef: :replace)
        end

        raw = mapi_prop(streams, '1013', max_bytes: 3 * 1024 * 1024)
        return nil unless raw.present?
        return raw if raw.encoding == Encoding::UTF_8 && raw.valid_encoding?

        raw_b = raw.b
        if raw_b.byteslice(0, 2) == "\xFF\xFE".b
          return raw_b.byteslice(2..).force_encoding('UTF-16LE').encode('UTF-8', invalid: :replace, undef: :replace)
        end

        charset = raw_b[0, 2048][/charset=["']?([a-zA-Z0-9_-]+)/i, 1]
        if charset
          begin
            return raw_b.dup.force_encoding(charset).encode('UTF-8', invalid: :replace, undef: :replace)
          rescue ArgumentError
            # fall through
          end
        end

        utf8 = raw_b.dup.force_encoding('UTF-8')
        return utf8 if utf8.valid_encoding?

        raw_b.force_encoding('Windows-1252').encode('UTF-8', invalid: :replace, undef: :replace)
      end

      def decompress_rtf(data)
        return nil if data.nil? || data.bytesize < 16

        comp_size, raw_size, magic, _crc = data.byteslice(0, 16).unpack('VVV V')
        return data.byteslice(16, raw_size) if magic == 0x414C454D # 'MELA' uncompressed
        return nil unless magic == 0x75465A4C && raw_size <= 4 * 1024 * 1024 # 'LZFu'

        dict = RTF_PREBUF.ljust(4096, "\x00")
        wp = RTF_PREBUF.bytesize
        out = +''.b
        pos = 16
        limit = [16 + comp_size - 12, data.bytesize].min

        while pos < limit && out.bytesize < raw_size
          flags = data.getbyte(pos)
          pos += 1
          8.times do |bit|
            break if pos >= limit || out.bytesize >= raw_size

            if (flags & (1 << bit)) == 0
              b = data.getbyte(pos)
              pos += 1
              out << b.chr
              dict.setbyte(wp, b)
              wp = (wp + 1) & 0xFFF
            else
              break if pos + 1 >= data.bytesize

              b1 = data.getbyte(pos)
              b2 = data.getbyte(pos + 1)
              pos += 2
              offset = (b1 << 4) | (b2 >> 4)
              break if offset == wp

              length = (b2 & 0x0F) + 2
              length.times do
                b = dict.getbyte(offset)
                offset = (offset + 1) & 0xFFF
                out << b.chr
                dict.setbyte(wp, b)
                wp = (wp + 1) & 0xFFF
                break if out.bytesize >= raw_size
              end
            end
          end
        end
        out
      end

      def rtf_to_text(rtf)
        str = rtf.dup.force_encoding('Windows-1252').encode('UTF-8', invalid: :replace, undef: :replace)
        str.gsub!(/\\par\b\s?/, "\n")
        str.gsub!(/\\line\b\s?/, "\n")
        str.gsub!(/\\tab\b\s?/, "\t")
        str.gsub!(/\\'([0-9a-fA-F]{2})/) { [$1.to_i(16)].pack('C').force_encoding('Windows-1252').encode('UTF-8', invalid: :replace) }
        str.gsub!(/\{\\(?:fonttbl|colortbl|stylesheet|\*\\[a-z]+)[^{}]*(?:\{[^{}]*\}[^{}]*)*\}/i, '')
        str.gsub!(/\\[a-z]+-?\d*\s?/i, '')
        str.gsub!(/[{}]/, '')
        str.strip
      end
    end
  end
end
