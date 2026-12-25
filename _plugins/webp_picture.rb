# 为渲染后的站内 PNG/JPG 图片提供 WebP <picture> 源，原格式保留为 fallback。
#
# 规则：
# - 仅当同名 .webp 文件存在于站点源码中时转换，未转换的图片原样输出；
# - 已在 <picture> 内的 <img>（如 pic.html / about.html 手工写法）跳过，避免重复包裹；
# - <script>/<style>/<pre> 内不处理；空 src（lightbox 占位图）跳过；
# - 保留 <img> 的所有原有属性（class/alt/loading/decoding/srcset 等）。
module SiteOptimizations
  module WebpPicture
    TOKEN = /<picture\b[^>]*>.*?<\/picture\s*>|<script\b[^>]*>.*?<\/script\s*>|<style\b[^>]*>.*?<\/style\s*>|<pre\b[^>]*>.*?<\/pre\s*>|<img\b[^>]*>/mi
    SRC_ATTR = /(?<![\w-])src\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i
    SRCSET_ATTR = /(?<![\w-])srcset\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i
    SIZES_ATTR = /(?<![\w-])sizes\s*=\s*(?:"([^"]*)"|'([^']*)')/i
    RASTER_EXT = /\.(?:png|jpe?g)\z/i

    module_function

    def process(html, site)
      return html unless html.is_a?(String) && html.include?("<img")
      return html if site.nil?

      html.gsub(TOKEN) do |match|
        match.match?(/\A<img\b/i) ? process_tag(match, site) : match
      end
    end

    def process_tag(tag, site)
      return tag if tag =~ /(?<![\w-])data-no-webp\b/i

      src = attr_value(tag, SRC_ATTR)
      srcset = attr_value(tag, SRCSET_ATTR)

      webp_srcset = convert_srcset(srcset, site) if srcset && !srcset.strip.empty?
      if (webp_srcset.nil? || webp_srcset.empty?) && src && !src.strip.empty?
        webp_url = webp_url_for(src, site)
        webp_srcset = webp_url if webp_url
      end
      return tag if webp_srcset.nil? || webp_srcset.empty?

      source = %(<source type="image/webp" srcset="#{webp_srcset}")
      sizes = attr_value(tag, SIZES_ATTR)
      source << %( sizes="#{sizes}") if sizes && !sizes.empty?
      source << ">"
      "<picture>#{source}#{tag}</picture>"
    end

    def attr_value(tag, regex)
      m = tag.match(regex)
      return nil unless m
      m[1] || m[2] || m[3]
    end

    def convert_srcset(srcset, site)
      converted = []
      srcset.split(",").each do |candidate|
        candidate = candidate.strip
        next if candidate.empty?
        parts = candidate.split(/\s+/, 2)
        webp = webp_url_for(parts[0], site)
        next unless webp
        converted << (parts[1] ? "#{webp} #{parts[1]}" : webp)
      end
      converted.join(", ")
    end

    def webp_url_for(url, site)
      return nil if url.nil? || url.empty?

      normalized = url
      if normalized =~ /\A(?:https?:)?\/\//i
        return nil unless same_host?(normalized, site)
        normalized = normalized.sub(%r{\A(?:https?:)?//[^/]+}i, "")
      end

      path = normalized.sub(/[?#].*\z/, "")
      return nil unless path =~ RASTER_EXT
      return nil unless asset_exists?(path, site)

      # 用带 query/fragment 的原 URL 做替换：RASTER_EXT 锚定 \z，带 ?v=2 时不会匹配，
      # 因此这里显式捕获后缀并保留，避免生成 srcset="...png?v=2" 却声明 image/webp。
      url.sub(/(\.(?:png|jpe?g))([?#].*)?\z/i) { "#{$1}.webp#{$2}" }
    end

    def same_host?(url, site)
      return false unless url =~ %r{\Ahttps?://}i
      site_url = site.config["url"].to_s
      site_url = "https://#{site_url}" unless site_url =~ %r{\Ahttps?://}i
      url_host = url[%r{\Ahttps?://[^/]+}i]
      site_host = site_url[%r{\Ahttps?://[^/]+}i]
      !url_host.nil? && !site_host.nil? && url_host.downcase == site_host.downcase
    end

    def asset_exists?(url_path, site)
      baseurl = site.config["baseurl"].to_s.chomp("/")
      rel = url_path
      if !baseurl.empty? && rel.start_with?(baseurl + "/")
        rel = rel[(baseurl.length + 1)..-1]
      end
      rel = rel.sub(%r{\A/+}, "")
      return false unless rel.start_with?("assets/")
      File.file?(File.join(site.source, rel))
    end

    def apply(document)
      output = document.output
      return unless output.is_a?(String)

      ext = document.respond_to?(:output_ext) ? document.output_ext : nil
      return if ext && ext != ".html"

      site = document.respond_to?(:site) ? document.site : nil
      return if site.nil?

      document.output = process(output, site)
    end
  end
end

Jekyll::Hooks.register :pages, :post_render do |page|
  SiteOptimizations::WebpPicture.apply(page)
end

Jekyll::Hooks.register :documents, :post_render do |doc|
  SiteOptimizations::WebpPicture.apply(doc)
end
