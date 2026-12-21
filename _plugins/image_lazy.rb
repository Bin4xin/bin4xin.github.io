# 为渲染后的 HTML 图片统一补充原生懒加载与异步解码属性。
#
# 规则：
# - 已显式声明 loading 的 <img>（如首屏 logo 的 loading="eager"）只补 decoding="async"；
# - 空 src / 无 src（lightbox 占位图 lb-img）跳过；
# - <script>/<style>/<pre> 内的内容不处理，避免改动代码或内联模板字符串；
# - 其余 <img> 统一补 loading="lazy" decoding="async"。
module SiteOptimizations
  module ImageLazy
    TOKEN = /<script\b[^>]*>.*?<\/script>|<style\b[^>]*>.*?<\/style>|<pre\b[^>]*>.*?<\/pre>|<img\b[^>]*>/mi
    SRC_RE = /\bsrc\s*=\s*(?:"([^"]*)"|'([^']*)')/i

    module_function

    def process(html)
      return html unless html.is_a?(String) && html.include?("<img")

      html.gsub(TOKEN) do |match|
        if match.start_with?("<img")
          process_tag(match)
        else
          match
        end
      end
    end

    def process_tag(tag)
      return tag if tag =~ /\bdata-no-lazy\b/i
      return tag if tag =~ /\bclass\s*=\s*["'][^"']*\blb-img\b/i || tag =~ /\bid\s*=\s*["']lb-img["']/i

      src_match = tag.match(SRC_RE)
      return tag if src_match.nil?

      src = src_match[1] || src_match[2]
      return tag if src.nil? || src.strip.empty?

      attrs = []
      unless tag =~ /\bloading\s*=/i
        attrs << 'loading="lazy"'
      end
      unless tag =~ /\bdecoding\s*=/i
        attrs << 'decoding="async"'
      end
      return tag if attrs.empty?

      add = attrs.join(" ")
      if tag =~ %r{/\s*>\s*\z}
        tag.sub(%r{\s*/\s*>\s*\z}, " #{add} />")
      else
        tag.sub(/>\s*\z/, " #{add}>")
      end
    end

    def apply(document)
      output = document.output
      return unless output.is_a?(String)

      ext = document.respond_to?(:output_ext) ? document.output_ext : nil
      return if ext && ext != ".html"

      document.output = process(output)
    end
  end
end

Jekyll::Hooks.register :pages, :post_render do |page|
  SiteOptimizations::ImageLazy.apply(page)
end

Jekyll::Hooks.register :documents, :post_render do |doc|
  SiteOptimizations::ImageLazy.apply(doc)
end
