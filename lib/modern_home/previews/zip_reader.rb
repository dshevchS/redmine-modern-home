# frozen_string_literal: true

require 'zlib'

module ModernHome
  module Previews
    class ZipReader
      EOCD_SIGNATURE = 0x06054b50
      CDFH_SIGNATURE = 0x02014b50
      LFH_SIGNATURE  = 0x04034b50
      MAX_ENTRY_BYTES = 15 * 1024 * 1024

      Entry = Struct.new(:name, :method, :comp_size, :uncomp_size, :local_offset, keyword_init: true)

      def initialize(path)
        @path = path
        @entries = nil
      end

      def entries
        @entries ||= read_central_directory
      end

      def entry_names
        entries.keys
      end

      def exist?(name)
        entries.key?(name)
      end

      def read(name, max_bytes: MAX_ENTRY_BYTES)
        entry = entries[name]
        return nil unless entry
        return nil if entry.uncomp_size > max_bytes || entry.comp_size > max_bytes

        File.open(@path, 'rb') do |f|
          f.seek(entry.local_offset)
          lfh = f.read(30)
          return nil unless lfh && lfh.bytesize == 30

          sig, _ver, _flags, _method, _time, _date, _crc, _csz, _usz, name_len, extra_len =
            lfh.unpack('VvvvvvVVVvv')
          return nil unless sig == LFH_SIGNATURE

          f.seek(name_len + extra_len, IO::SEEK_CUR)
          raw = f.read(entry.comp_size)
          return nil unless raw && raw.bytesize == entry.comp_size

          case entry.method
          when 0
            raw
          when 8
            inflate_raw(raw, max_bytes)
          else
            nil
          end
        end
      end

      private

      def inflate_raw(raw, max_bytes)
        zstream = Zlib::Inflate.new(-Zlib::MAX_WBITS)
        out = +''
        zstream.inflate(raw) do |chunk|
          out << chunk
          raise 'Entry exceeds max preview size' if out.bytesize > max_bytes
        end
        out
      ensure
        zstream&.close rescue nil
      end

      def read_central_directory
        size = File.size(@path)
        return {} if size < 22

        tail_len = [size, 65_557].min
        tail = File.open(@path, 'rb') do |f|
          f.seek(size - tail_len)
          f.read(tail_len)
        end

        eocd_pos = find_eocd(tail)
        return {} unless eocd_pos

        _sig, _disk, _cd_disk, _disk_entries, total_entries, cd_size, cd_offset, _comment_len =
          tail.byteslice(eocd_pos, 22).unpack('VvvvvVVv')
        return {} if cd_offset + cd_size > size || cd_size > 10 * 1024 * 1024

        cd_buf = File.open(@path, 'rb') do |f|
          f.seek(cd_offset)
          f.read(cd_size)
        end
        return {} unless cd_buf && cd_buf.bytesize == cd_size

        map = {}
        pos = 0
        total_entries.times do
          break if pos + 46 > cd_buf.bytesize

          sig, _v_made, _v_need, _flags, method, _time, _date, _crc, comp_size, uncomp_size,
            name_len, extra_len, comment_len, _disk_no, _int_attr, _ext_attr, local_offset =
              cd_buf.byteslice(pos, 46).unpack('VvvvvvvVVVvvvvvVV')
          break unless sig == CDFH_SIGNATURE

          name_start = pos + 46
          break if name_start + name_len > cd_buf.bytesize

          raw_name = cd_buf.byteslice(name_start, name_len).force_encoding('UTF-8')
          raw_name = raw_name.encode('UTF-8', 'CP850', invalid: :replace, undef: :replace) unless raw_name.valid_encoding?

          map[raw_name] = Entry.new(
            name: raw_name,
            method: method,
            comp_size: comp_size,
            uncomp_size: uncomp_size,
            local_offset: local_offset
          )
          pos = name_start + name_len + extra_len + comment_len
        end
        map
      end

      def find_eocd(buf)
        sig_bytes = [EOCD_SIGNATURE].pack('V')
        idx = buf.rindex(sig_bytes)
        while idx
          if idx + 22 <= buf.bytesize
            comment_len = buf.byteslice(idx + 20, 2).unpack1('v')
            return idx if idx + 22 + comment_len == buf.bytesize
          end
          break if idx == 0

          idx = buf.rindex(sig_bytes, idx - 1)
        end
        nil
      end
    end
  end
end
