# frozen_string_literal: true

require 'mail'
require 'nokogiri'

module ModernHome
  module Previews
    module EmailPreview
      ALLOWED_TAGS = %w[
        div span p br hr h1 h2 h3 h4 h5 h6
        b strong i em u s del sub sup small code pre blockquote
        ul ol li dl dt dd
        table thead tbody tfoot tr th td
        a img
      ].freeze

      ALLOWED_ATTRS = %w[
        href src alt title colspan rowspan align valign width height
      ].freeze

      module_function

      def from_msg(path)
        parsed = MsgReader.parse(path)
        return nil unless parsed

        format_email(parsed)
      end

      def from_eml(path)
        return nil if File.size(path) > 20 * 1024 * 1024

        mail = Mail.read(path)
        inline_cids = {}
        attachments = []

        mail.attachments.each do |att|
          cid = att.cid.to_s.strip
          mime = att.mime_type.to_s
          raw = att.body.decoded
          if cid.present? && att.inline? && mime.start_with?('image/') && raw.bytesize <= 2 * 1024 * 1024
            inline_cids[cid] = "data:#{mime};base64,#{[raw].pack('m0')}"
          else
            attachments << { filename: att.filename.presence || 'attachment', size: raw.bytesize }
          end
        end

        html_body = decode_mail_part(mail.html_part) || (mail.mime_type == 'text/html' ? decode_mail_part(mail) : nil)
        text_body = decode_mail_part(mail.text_part) || (!mail.multipart? && mail.mime_type != 'text/html' ? decode_mail_part(mail) : nil)

        format_email(
          subject: mail.subject,
          from: Array(mail[:from]&.formatted || mail.from).join(', '),
          to: Array(mail[:to]&.formatted || mail.to).join(', '),
          cc: Array(mail[:cc]&.formatted || mail.cc).join(', '),
          date: mail.date,
          html_body: html_body,
          text_body: text_body,
          inline_cids: inline_cids,
          attachments: attachments
        )
      end

      def decode_mail_part(part)
        return nil unless part

        raw = part.decoded
        charset = part.charset.presence || 'UTF-8'
        str = raw.dup.force_encoding(charset).encode('UTF-8', invalid: :replace, undef: :replace)
        str
      rescue StandardError
        raw.to_s.dup.force_encoding('UTF-8').scrub
      end

      def format_email(data)
        sanitized_html =
          if data[:html_body].present?
            sanitize_email_html(data[:html_body], data[:inline_cids] || {})
          end

        return nil if sanitized_html.blank? && data[:text_body].blank? && data[:subject].blank?

        {
          kind: :email,
          subject: data[:subject],
          from: data[:from],
          to: data[:to],
          cc: data[:cc],
          date: data[:date],
          html_body: sanitized_html,
          text_body: data[:text_body],
          attachments: data[:attachments] || []
        }
      end

      def sanitize_email_html(html, inline_cids)
        doc = Nokogiri::HTML::Document.parse(html)
        body = doc.at_css('body') || doc

        body.css('script, style, head, meta, link, iframe, object, embed, form, input, button, svg, base').remove

        fragment = Nokogiri::HTML::DocumentFragment.parse(body.inner_html)
        fragment.traverse do |node|
          next unless node.element?

          tag = node.name.downcase
          unless ALLOWED_TAGS.include?(tag)
            node.replace(node.children)
            next
          end

          node.attribute_nodes.each do |attr|
            aname = attr.name.downcase
            unless ALLOWED_ATTRS.include?(aname)
              attr.remove
              next
            end

            if aname == 'href'
              val = attr.value.to_s.strip
              if val !~ /\A(?:https?:|mailto:|#)/i
                attr.remove
              else
                node['target'] = '_blank'
                node['rel'] = 'noopener noreferrer'
              end
            elsif aname == 'src'
              val = attr.value.to_s.strip
              if val.start_with?('cid:')
                cid_key = val.sub(/\Acid:/i, '').gsub(/\A<|>\z/, '')
                if inline_cids[cid_key]
                  node['src'] = inline_cids[cid_key]
                else
                  node.remove
                end
              elsif val !~ /\Adata:image\/(?:png|jpeg|jpg|gif|webp);base64,/i
                # Do not load external remote tracking images automatically
                node.remove
              end
            end
          end
        end

        fragment.to_html
      end
    end
  end
end
