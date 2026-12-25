# 构建期 CSS 按需裁剪（轻量 PurgeCSS）：
# 在站点写出后扫描所有已渲染 HTML 的 class/id、内联脚本与 JS 文件中的动态类名，
# 移除输出 CSS 里不再使用的 class/id 选择器，保留标签/属性/伪类选择器、
# @font-face、@keyframes 等 at-rule 以及动态状态类白名单。
# 源码 CSS 不被修改，因此每次构建都会按当前站点内容重新计算，新增文章/组件可直接生效。
require "set"

module SiteOptimizations
  module CssPrune
    CONDITIONAL_AT_RULES = %w[@media @supports @document @layer @container @scope].freeze
    # 运行时由 Swiper 等库/脚本拼装添加、不会作为完整 class 出现在 HTML 中的状态类。
    SWIPER_CLASSES = %w[
      swiper swiper-3d swiper-android swiper-autoheight swiper-backface-hidden
      swiper-button-disabled swiper-button-hidden swiper-button-lock swiper-button-next swiper-button-prev
      swiper-cards swiper-centered swiper-creative swiper-css-mode swiper-cube swiper-cube-shadow
      swiper-fade swiper-flip swiper-free-mode swiper-grid swiper-grid-column swiper-horizontal swiper-ios
      swiper-lazy-preloader swiper-lazy-preloader-black swiper-lazy-preloader-white swiper-navigation-disabled
      swiper-notification swiper-pagination swiper-pagination-bullet swiper-pagination-bullet-active
      swiper-pagination-bullet-active-main swiper-pagination-bullet-active-next swiper-pagination-bullet-active-next-next
      swiper-pagination-bullet-active-prev swiper-pagination-bullet-active-prev-prev swiper-pagination-bullets
      swiper-pagination-bullets-dynamic swiper-pagination-clickable swiper-pagination-custom
      swiper-pagination-disabled swiper-pagination-fraction swiper-pagination-hidden swiper-pagination-horizontal
      swiper-pagination-lock swiper-pagination-progressbar swiper-pagination-progressbar-fill
      swiper-pagination-progressbar-opposite swiper-pagination-vertical swiper-rtl swiper-scrollbar
      swiper-scrollbar-cursor-drag swiper-scrollbar-disabled swiper-scrollbar-drag swiper-scrollbar-horizontal
      swiper-scrollbar-lock swiper-scrollbar-vertical swiper-slide swiper-slide-active swiper-slide-invisible-blank
      swiper-slide-next swiper-slide-prev swiper-slide-shadow swiper-slide-shadow-bottom swiper-slide-shadow-cube
      swiper-slide-shadow-flip swiper-slide-shadow-left swiper-slide-shadow-right swiper-slide-shadow-top
      swiper-slide-visible swiper-slide-zoomed swiper-vertical swiper-virtual swiper-watch-progress swiper-wrapper
      swiper-zoom-container
    ].freeze

    # 运行时由脚本拼装、不会以完整 class 出现在 HTML 中的类名（flipclock /time 页）。
    FLIPCLOCK_CLASSES = %w[
      flip-clock-wrapper flip-clock-divider flip-clock-dot flip-clock-meridium
      flip-clock-label flip-clock-card flip-clock-value flip-clock-ur
      flip-clock-active flip-clock-before
      inn up down shadow flip top bottom play
    ].freeze

    # 运行时动态加载、不会直接出现在 <script src> 里的 JS 目录，仍需扫描以保留其类名。
    DYNAMIC_JS_GLOBS = [
      File.join("assets", "flipclock", "**", "*.js"),
      File.join("assets", "js", "ajax", "**", "*.js")
    ].freeze

    SAFELIST = (
      %w[
        active in show fade collapse collapsing open
        disabled hidden visible
        modal-open modal-backdrop tooltip tooltip-inner tooltip-arrow
        popover popover-title popover-content
        is-active is-open is-visible is-hidden is-collapsed is-sidebar-collapsed
        is-filtering is-on is-extra is-dragging is-handle-hot is-hot is-dismissing
        is-struck is-copied is-switching is-tags-open sp-copy-done
        has-hl-lines toc-h2 toc-h3 toc-h4
        doc-toc-item doc-nav-item doc-nav-group doc-copy-btn
      ] + SWIPER_CLASSES + FLIPCLOCK_CLASSES
    ).freeze

    class Parser
      def initialize(css, used_classes, used_ids)
        @s = css
        @len = css.length
        @i = 0
        @used_classes = used_classes
        @used_ids = used_ids
      end

      def parse
        parse_rules(false)
      end

      private

      def parse_rules(stop_at_brace)
        out = +""
        while @i < @len
          skip_ws_comments
          break if @i >= @len

          c = @s[@i]
          if c == "}"
            @i += 1
            return out if stop_at_brace
            next
          elsif c == ";"
            @i += 1
            next
          end

          prelude, delim = read_prelude
          prelude = prelude.strip
          case delim
          when ";"
            out << prelude << ";\n" unless prelude.empty?
          when "{"
            if prelude.start_with?("@")
              name = prelude[/\A@[-\w]+/i].to_s.downcase
              if CONDITIONAL_AT_RULES.include?(name)
                inner = parse_rules(true)
                out << prelude << "{" << inner << "}\n" unless inner.strip.empty?
              else
                body = read_balanced_body
                out << prelude << "{" << body << "}\n"
              end
            else
              filtered = filter_selectors(prelude)
              if filtered.empty?
                read_balanced_body
              else
                body = read_balanced_body
                out << filtered << "{" << body << "}\n"
              end
            end
          else
            break
          end
        end
        out
      end

      def skip_ws_comments
        loop do
          @i += 1 while @i < @len && @s[@i] =~ /\s/
          if @s[@i, 2] == "/*"
            j = @s.index("*/", @i + 2)
            @i = j ? j + 2 : @len
          else
            break
          end
        end
      end

      def read_prelude
        buf = +""
        paren = 0
        bracket = 0
        while @i < @len
          c = @s[@i]
          if c == "/" && @s[@i + 1] == "*"
            j = @s.index("*/", @i + 2)
            @i = j ? j + 2 : @len
            next
          end
          if c == '"' || c == "'"
            buf << read_string
            next
          end
          if c == "\\"
            buf << c
            @i += 1
            if @i < @len
              buf << @s[@i]
              @i += 1
            end
            next
          end
          if c == "("
            paren += 1
          elsif c == ")" && paren > 0
            paren -= 1
          elsif c == "["
            bracket += 1
          elsif c == "]" && bracket > 0
            bracket -= 1
          elsif paren == 0 && bracket == 0 && (c == "{" || c == ";" || c == "}")
            @i += 1
            return [buf, c]
          end
          buf << c
          @i += 1
        end
        [buf, nil]
      end

      def read_string
        quote = @s[@i]
        buf = String.new(quote)
        @i += 1
        while @i < @len
          c = @s[@i]
          buf << c
          @i += 1
          if c == "\\"
            if @i < @len
              buf << @s[@i]
              @i += 1
            end
          elsif c == quote
            break
          end
        end
        buf
      end

      # 调用时上一个字符 '{' 已被消费；返回花括号内部原文并消费匹配的 '}'。
      def read_balanced_body
        buf = +""
        depth = 1
        while @i < @len
          c = @s[@i]
          if c == "/" && @s[@i + 1] == "*"
            j = @s.index("*/", @i + 2)
            @i = j ? j + 2 : @len
            buf << " "
            next
          elsif c == '"' || c == "'"
            buf << read_string
            next
          elsif c == "\\"
            buf << c
            @i += 1
            if @i < @len
              buf << @s[@i]
              @i += 1
            end
            next
          elsif c == "{"
            depth += 1
            buf << c
            @i += 1
          elsif c == "}"
            depth -= 1
            @i += 1
            return buf if depth.zero?
            buf << c
          else
            buf << c
            @i += 1
          end
        end
        buf
      end

      def filter_selectors(prelude)
        split_top_level_commas(prelude)
          .map(&:strip)
          .reject(&:empty?)
          .select { |sel| selector_used?(sel) }
          .join(",")
      end

      def split_top_level_commas(str)
        parts = []
        buf = +""
        paren = 0
        bracket = 0
        i = 0
        while i < str.length
          c = str[i]
          if c == "\\"
            buf << c
            i += 1
            if i < str.length
              buf << str[i]
              i += 1
            end
            next
          elsif c == '"' || c == "'"
            quote = c
            buf << c
            i += 1
            while i < str.length
              ch = str[i]
              buf << ch
              i += 1
              if ch == "\\"
                if i < str.length
                  buf << str[i]
                  i += 1
                end
              elsif ch == quote
                break
              end
            end
            next
          elsif c == "("
            paren += 1
          elsif c == ")" && paren > 0
            paren -= 1
          elsif c == "["
            bracket += 1
          elsif c == "]" && bracket > 0
            bracket -= 1
          elsif c == "," && paren.zero? && bracket.zero?
            parts << buf
            buf = +""
            i += 1
            next
          end
          buf << c
          i += 1
        end
        parts << buf unless buf.empty?
        parts
      end

      def selector_used?(sel)
        classes = []
        ids = []
        i = 0
        while i < sel.length
          c = sel[i]
          if c == "\\"
            i += 2
            next
          elsif c == '"' || c == "'"
            i = skip_string(sel, i)
            next
          elsif c == "["
            i = skip_bracket(sel, i)
            next
          elsif (m = sel[i, 8].match(/\A:(?:not|is|where|has)\(/i))
            i = skip_paren(sel, i + m[0].length)
            next
          elsif c == "."
            if i + 1 < sel.length && ident_start?(sel[i + 1])
              name, i = read_ident(sel, i + 1)
              classes << name unless name.empty?
              next
            end
          elsif c == "#"
            if i + 1 < sel.length && ident_start?(sel[i + 1])
              name, i = read_ident(sel, i + 1)
              ids << name unless name.empty?
              next
            end
          end
          i += 1
        end
        classes.all? { |name| @used_classes.include?(name) } &&
          ids.all? { |name| @used_ids.include?(name) }
      end

      def ident_start?(c)
        c =~ /[A-Za-z_-]/
      end

      def read_ident(str, j)
        start = j
        while j < str.length
          c = str[j]
          if c =~ /[A-Za-z0-9_-]/
            j += 1
          elsif c == "\\"
            j += 1
            if j < str.length && str[j] =~ /[0-9a-fA-F]/
              hex = str[j, 6][/\A[0-9a-fA-F]{1,6}/]
              j += hex.length
              j += 1 if j < str.length && str[j] =~ /\s/
            elsif j < str.length
              j += 1
            end
          else
            break
          end
        end
        raw = str[start...j]
        decoded = raw.gsub(/\\([0-9a-fA-F]{1,6})\s?|\\(.)/) do
          $1 ? [$1.to_i(16)].pack("U") : $2
        end
        [decoded, j]
      end

      def skip_string(str, i)
        quote = str[i]
        i += 1
        while i < str.length
          c = str[i]
          i += 1
          if c == "\\"
            i += 1 if i < str.length
          elsif c == quote
            break
          end
        end
        i
      end

      def skip_bracket(str, i)
        i += 1
        while i < str.length
          c = str[i]
          if c == "\\"
            i += 2
            next
          elsif c == '"' || c == "'"
            i = skip_string(str, i)
            next
          elsif c == "]"
            return i + 1
          end
          i += 1
        end
        i
      end

      def skip_paren(str, i)
        depth = 1
        while i < str.length
          c = str[i]
          if c == "\\"
            i += 2
            next
          elsif c == '"' || c == "'"
            i = skip_string(str, i)
            next
          elsif c == "("
            depth += 1
          elsif c == ")"
            depth -= 1
            return i + 1 if depth.zero?
          end
          i += 1
        end
        i
      end
    end

    module_function

    def collect_used_tokens(dest)
      classes = Set.new(SAFELIST)
      ids = Set.new
      script_paths = Set.new
      Dir.glob(File.join(dest, "**/*.html")).each do |path|
        html = File.read(path, encoding: "UTF-8", invalid: :replace, undef: :replace)
        html.scan(/\bclass\s*=\s*(?:"([^"]*)"|'([^']*)')/i) do |dq, sq|
          (dq || sq).to_s.split.each { |c| classes << c unless c.empty? }
        end
        html.scan(/\bid\s*=\s*(?:"([^"]*)"|'([^']*)')/i) do |dq, sq|
          v = (dq || sq).to_s.strip
          ids << v unless v.empty? || v.include?("{{")
        end
        html.scan(/<script\b[^>]*>(.*?)<\/script>/mi) do |m|
          m[0].scan(/[A-Za-z_][A-Za-z0-9_-]*/) do |t|
            classes << t
            ids << t
          end
        end
        html.scan(/\bon[a-z]+\s*=\s*(?:"([^"]*)"|'([^']*)')/i) do |dq, sq|
          (dq || sq).to_s.scan(/[A-Za-z_][A-Za-z0-9_-]*/) do |t|
            classes << t
            ids << t
          end
        end
        # 记录页面真正引用的外链脚本，后面只扫描这些文件。
        html.scan(/<script\b[^>]*\bsrc\s*=\s*(?:"([^"]*)"|'([^']*)')/i) do |dq, sq|
          src = (dq || sq).to_s.strip
          next if src.empty? || src.include?("{{")
          next if src =~ %r{\A(?:[a-z][a-z0-9+.-]*:)?//}i

          rel = src.sub(/[?#].*\z/, "").sub(%r{\A/}, "")
          next if rel.empty?

          script_paths << File.join(dest, rel)
          script_paths << File.join(File.dirname(path), rel)
        end
      end
      # 只扫描「页面实际引用的 JS」+「运行时动态加载的目录」。此前无差别扫描
      # assets/js/**/*.js（含从未加载的 FontAwesome JS 约 6MB），等于把整本标识符词典
      # 塞进白名单，裁剪对 class 选择器几乎失效；同时 assets/flipclock/ 不在扫描范围，
      # 导致 /time 页的翻牌时钟样式被整段裁掉。
      DYNAMIC_JS_GLOBS.each do |glob|
        Dir.glob(File.join(dest, glob)).each { |p| script_paths << p }
      end
      script_paths.each do |path|
        next unless File.file?(path)

        js = File.read(path, encoding: "UTF-8", invalid: :replace, undef: :replace)
        js.scan(/[A-Za-z_][A-Za-z0-9_-]*/) do |t|
          classes << t
          ids << t
        end
      end
      [classes, ids]
    end

    def run(site)
      dest = site.dest
      classes, ids = collect_used_tokens(dest)
      total_before = 0
      total_after = 0
      files = 0
      Dir.glob(File.join(dest, "**/*.css")).each do |path|
        css = File.read(path, encoding: "UTF-8", invalid: :replace, undef: :replace)
        pruned = Parser.new(css, classes, ids).parse
        next if pruned.empty? || pruned == css
        File.write(path, pruned)
        total_before += css.bytesize
        total_after += pruned.bytesize
        files += 1
        if ENV["CSS_PURGE_DEBUG"]
          warn "[css_prune] #{path.sub("#{dest}/", "")}: #{css.bytesize} -> #{pruned.bytesize} bytes"
        end
      end
      if ENV["CSS_PURGE_DEBUG"]
        warn "[css_prune] #{files} files: #{total_before} -> #{total_after} bytes (used classes=#{classes.size}, ids=#{ids.size})"
      end
    end
  end
end

Jekyll::Hooks.register :site, :post_write do |site|
  next if site.config["css_purge"] == false
  SiteOptimizations::CssPrune.run(site)
end
