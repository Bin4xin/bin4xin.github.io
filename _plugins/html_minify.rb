# 安全压缩输出 HTML：只做不会改变渲染结果的删减。
#
# 规则：
# - <script>/<style>/<pre>/<textarea>/<xmp> 整块原样保留（含标签本身与内部空白/注释）；
# - 移除普通 HTML 注释，保留条件注释（<!--[if ...]> 与 <!--<![endif]-->）；
# - 标签之间的纯空白文本节点折叠为单个空格；相邻标签只要有一个是块级元素就整个删除；
# - 混合文本、属性值、doctype 等一律不改，避免破坏 white-space: pre 内容与脚本字符串。
#
# 之所以不用 _layouts/compress.html：它的 endings/comments 步骤会删掉内联脚本字符串里的
# "</div>" 之类片段和脚本内的注释（本站 321 个内联脚本含此类字符串、207 个含 <!--），
# 且空白折叠不区分脚本/样式内容，风险不可控。
module SiteOptimizations
  module HtmlMinify
    RAW_ELEMENTS = %w[script style pre textarea xmp].freeze
    BLOCK_ELEMENTS = %w[
      address article aside blockquote body details dialog dd div dl dt
      fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 head header
      hgroup hr html li main nav ol p pre section summary table tbody td
      tfoot th thead title tr ul meta link base
    ].freeze
    TAG_NAME = /\A<\/?([a-zA-Z][a-zA-Z0-9:-]*)/

    module_function

    def minify(html)
      out = +""
      pos = 0
      len = html.length
      last_tag = nil

      while pos < len
        lt = html.index("<", pos)
        unless lt
          out << collapse_text(html[pos..-1], last_tag, nil)
          break
        end

        out << collapse_text(html[pos...lt], last_tag, peek_tag_name(html, lt)) if lt > pos

        if html[lt, 4] == "<!--"
          close = html.index("-->", lt + 4)
          if close.nil?
            out << html[lt..-1]
            break
          end
          comment = html[lt..(close + 2)]
          out << comment if keep_comment?(comment)
          pos = close + 3
          next
        end

        tag_end = find_tag_end(html, lt)
        if tag_end.nil?
          out << html[lt..-1]
          break
        end

        tag = html[lt..tag_end]
        out << tag
        pos = tag_end + 1

        match = tag.match(TAG_NAME)
        next unless match

        name = match[1].downcase
        last_tag = name
        next if tag.start_with?("</")
        next unless RAW_ELEMENTS.include?(name) && tag !~ %r{/>\s*\z}

        close_match = %r{</#{Regexp.escape(name)}\s*>}i.match(html, pos)
        if close_match
          out << html[pos...close_match.end(0)]
          pos = close_match.end(0)
        else
          out << html[pos..-1]
          break
        end
      end

      out
    end

    def keep_comment?(comment)
      comment.start_with?("<!--[if") || comment.start_with?("<!--<![endif]") || comment.start_with?("<!--[")
    end

    def peek_tag_name(html, lt)
      match = html[lt, 64].match(TAG_NAME)
      match ? match[1].downcase : nil
    end

    def collapse_text(text, prev_tag, next_tag)
      return text unless text.match?(/\A[ \t\r\n\f]*\z/)
      return "" if text.empty?
      return "" if prev_tag.nil? || next_tag.nil?
      return "" if BLOCK_ELEMENTS.include?(prev_tag) || BLOCK_ELEMENTS.include?(next_tag)

      " "
    end

    # 找到标签结束的 ">"，跳过引号内的 ">"
    def find_tag_end(html, lt)
      quote = nil
      i = lt + 1
      while i < html.length
        ch = html[i]
        if quote
          quote = nil if ch == quote
        elsif ch == '"' || ch == "'"
          quote = ch
        elsif ch == ">"
          return i
        end
        i += 1
      end
      nil
    end

    def apply(site)
      return unless site.config["html_minify"]

      files = 0
      before = 0
      after = 0
      Dir.glob(File.join(site.dest, "**", "*.html")).sort.each do |path|
        # 按字节处理：所有分隔符都是 ASCII，UTF-8 多字节序列不含 ASCII 字节，
        # 以 BINARY 读取可避免 Ruby 对 UTF-8 字符串按下标访问时的线性扫描。
        content = File.binread(path)
        minified = minify(content)
        next if minified.length >= content.length

        File.binwrite(path, minified)
        files += 1
        before += content.length
        after += minified.length
      end

      if ENV["HTML_MINIFY_DEBUG"] == "1"
        puts "HTML minify: #{files} files, #{before} -> #{after} B " \
             "(#{after * 100.0 / before}%)"
      end
    end
  end
end

Jekyll::Hooks.register :site, :post_write do |site|
  SiteOptimizations::HtmlMinify.apply(site)
end
