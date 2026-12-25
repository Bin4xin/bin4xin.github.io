# 给 target="_blank" 的链接补 rel="noopener noreferrer"。
#
# 正文里 295 处 kramdown 属性列表（[text](url){:target="_blank"}）、_includes 与
# _layouts 手写的 target="_blank" 都不会自动带上 rel。逐条改源文件既容易遗漏，
# 也会让以后新写的正文继续漏；这里在写盘后统一从渲染结果补齐。
#
# 只处理真实的 <a> 起始标签：
# - 跳过 HTML 注释、<script>、<style> 整块（避免改动脚本字符串里的示例代码）；
# - 代码块里的示例已由 kramdown 转义成 &lt;a ...&gt;，不会命中；
# - 已有 rel 时合并 token，保留原有值（如 nofollow）而不是整条覆盖。
module SiteOptimizations
  module BlankLinkRel
    SKIP_RAW_ELEMENTS = %w[script style].freeze
    TARGET_BLANK_RE = /\btarget\s*=\s*["']_blank["']/i.freeze
    REL_RE = /\brel\s*=\s*(["'])(.*?)\1/i.freeze

    module_function

    def fix_anchor(tag)
      return tag unless tag =~ TARGET_BLANK_RE

      if (m = tag.match(REL_RE))
        quote = m[1]
        tokens = m[2].split(/\s+/).reject(&:empty?)
        lower = tokens.map(&:downcase)
        added = []
        added << "noopener" unless lower.include?("noopener")
        added << "noreferrer" unless lower.include?("noreferrer")
        return tag if added.empty?

        replacement = "rel=#{quote}#{(tokens + added).join(' ')}#{quote}"
        tag[0...m.begin(0)] + replacement + tag[m.end(0)..]
      else
        tag.sub(/(\s*\/?>)\z/) { " rel=\"noopener noreferrer\"#{Regexp.last_match(1)}" }
      end
    end

    # 扫描 HTML 标签边界（引号内的 > 不算结束），整块跳过 script/style/注释。
    def add_noopener(html)
      out = +""
      pos = 0
      while (lt = html.index("<", pos))
        out << html[pos...lt]

        if html[lt, 4] == "<!--"
          close = html.index("-->", lt + 4)
          if close
            out << html[lt..(close + 2)]
            pos = close + 3
            next
          end
        end

        i = lt + 1
        quote = nil
        while i < html.length
          ch = html[i]
          if quote
            quote = nil if ch == quote
          elsif ch == '"' || ch == "'"
            quote = ch
          elsif ch == ">"
            break
          end
          i += 1
        end
        if i >= html.length
          out << html[lt..]
          pos = html.length
          break
        end

        tag = html[lt..i]
        pos = i + 1
        out << (tag.match?(/\A<a\b/i) ? fix_anchor(tag) : tag)

        m = /\A<(script|style)\b/i.match(tag)
        next unless m && tag !~ %r{/>\s*\z}

        name = m[1].downcase
        close_match = %r{</#{Regexp.escape(name)}\s*>}i.match(html, pos)
        next unless close_match

        out << html[pos...close_match.end(0)]
        pos = close_match.end(0)
      end
      out << html[pos..] if pos < html.length
      out
    end

    def apply(site)
      Dir.glob(File.join(site.dest, "**", "*.html")).sort.each do |path|
        content = File.binread(path)
        updated = add_noopener(content)
        next if updated == content

        File.binwrite(path, updated)
      end
    end
  end
end

Jekyll::Hooks.register :site, :post_write do |site|
  SiteOptimizations::BlankLinkRel.apply(site)
end
