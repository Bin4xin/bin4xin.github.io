#!/usr/bin/env ruby
# frozen_string_literal: true
#
# 提交门禁的检查实现，由 scripts/gate.sh 调用。三个子命令：
#
#   repo                     仓库级不变量（不构建）
#   staged [file...]         暂存区增量检查（不传文件时自动取 git 暂存区）
#   output <dest>            构建产物断言（需先 jekyll build）
#
# 输出约定：每条结论一行，前缀 FAIL / WARN / INFO；进程退出码 1 表示存在 FAIL。
# 只依赖 stdlib，因此不需要 bundle exec。语法保持 Ruby 2.6 兼容（部署 CI 仍在 2.6）。
#
# 设计取舍：
#   - FAIL 只用于「会破坏站点 / 泄漏 / 明确是 bug」的项；无法静态确证的一律 WARN，
#     避免门禁变成天天挡路的噪音。
#   - 仓库模式下 URL 由 front matter + _config.yml 推导；产物模式下以内链是否真实落地为准。
#     因此 staged/repo 模式可能与真实构建有偏差，full 模式（构建后）才是权威判定。

require "yaml"
require "date"
require "json"
require "set"
require "cgi"
require "base64"

begin
  require "rexml/document"
  REXML_AVAILABLE = true
rescue LoadError
  REXML_AVAILABLE = false
end

ROOT = File.expand_path("..", __dir__)

FAILURES = []
WARNINGS = []

def fail!(msg)
  FAILURES << msg
  puts "FAIL  #{msg}"
end

def warn!(msg)
  WARNINGS << msg
  puts "WARN  #{msg}"
end

def info(msg)
  puts "INFO  #{msg}"
end

# ---------------------------------------------------------------- 文件枚举

# 扫描时跳过的目录：构建产物、依赖缓存、独立 wiki 克隆、仅供仓库使用的提示词目录
SKIP_DIRS = %w[
  .git _site vendor node_modules .jekyll-cache .sass-cache .jekyll-metadata
  bin4xin.github.io.wiki _prompts .bundle
].freeze

CONTENT_EXT = %w[.md .markdown .html .htm .xml .json .txt].freeze

def each_file(dir = ROOT, &block)
  Dir.children(dir).sort.each do |entry|
    next if SKIP_DIRS.include?(entry)

    path = File.join(dir, entry)
    if File.directory?(path)
      next if File.symlink?(path)

      each_file(path, &block)
    elsif File.file?(path)
      block.call(path)
    end
  end
end

def rel(path)
  path.to_s.sub(%r{\A#{Regexp.escape(ROOT)}/}, "")
end

def read(path)
  File.read(path, encoding: "UTF-8", invalid: :replace, undef: :replace)
rescue SystemCallError => e
  warn!("无法读取 #{rel(path)}: #{e.message}")
  ""
end

def git(*args)
  out = nil
  IO.popen(["git", "-C", ROOT] + args) { |io| out = io.read }
  status = $?
  [status ? status.success? : false, out.to_s]
end

def tracked_files
  ok, out = git("ls-files", "-z")
  return [] unless ok

  out.split("\0").reject(&:empty?)
end

def staged_files
  ok, out = git("diff", "--cached", "--name-only", "--diff-filter=ACMR", "-z")
  return [] unless ok

  out.split("\0").reject(&:empty?)
end

def staged_added_text(files)
  return "" if files.empty?

  ok, out = git("diff", "--cached", "-U0", "--", *files)
  return "" unless ok

  out
end

def content_files
  out = []
  each_file do |path|
    r = rel(path)
    next unless CONTENT_EXT.include?(File.extname(r).downcase)
    next if r.start_with?("assets/", "scripts/", ".github/", ".githooks/", "_data/", "_layouts/", "_includes/")

    out << path
  end
  out
end

def template_files
  out = []
  each_file do |path|
    r = rel(path)
    next unless CONTENT_EXT.include?(File.extname(r).downcase)
    next if r.start_with?("_posts/", "_document/", "assets/", "scripts/", ".github/", ".githooks/", "_data/")

    out << path
  end
  out
end

def code_files
  out = []
  each_file do |path|
    r = rel(path)
    next if r.start_with?("_posts/", "_document/", "bin4xin.github.io.wiki/")

    ext = File.extname(r).downcase
    if r.start_with?("_plugins/", "scripts/", ".github/", ".githooks/", "_data/", "_includes/", "_layouts/", "_primaryindex/")
      out << path
    elsif r == "_config.yml"
      out << path
    elsif r.start_with?("assets/js/") && ext == ".js"
      out << path
    end
  end
  out
end

# ---------------------------------------------------------------- YAML / front matter

def parse_yaml(str, path, strict = true)
  YAML.safe_load(str, permitted_classes: [Date, Time], aliases: true)
rescue Psych::SyntaxError => e
  if strict
    fail!("YAML 语法错误：#{rel(path)}: #{e.message}")
  else
    warn!("YAML 语法可疑（未按 front matter 处理）：#{rel(path)}: #{e.message}")
  end
  nil
rescue StandardError => e
  if strict
    fail!("YAML 解析失败：#{rel(path)}: #{e.class}: #{e.message}")
  else
    warn!("YAML 解析可疑（未按 front matter 处理）：#{rel(path)}: #{e.class}: #{e.message}")
  end
  nil
end

# 只有「第一行是 --- 且块内首个非空行形如 key:」才认定为 front matter；
# 否则（例如正文以水平分割线开头）只告警，避免把历史内容误判成门禁阻断项。
def front_matter(path)
  text = read(path)
  return nil unless text.start_with?("---")

  m = text.match(/\A---[ \t]*\r?\n(.*?)^---[ \t]*(?:\r?\n|\z)/m)
  return nil unless m

  block = m[1]
  first_line = block.lines.map(&:strip).reject(&:empty?).first.to_s
  looks_like_front_matter = first_line.empty? || first_line =~ /\A[A-Za-z_][A-Za-z0-9_.-]*\s*:/
  data = parse_yaml(block, path, looks_like_front_matter)
  data.is_a?(Hash) ? data : {}
end

def load_config
  path = File.join(ROOT, "_config.yml")
  unless File.file?(path)
    fail!("缺少 _config.yml")
    return {}
  end
  data = parse_yaml(read(path), path)
  data.is_a?(Hash) ? data : {}
end

def check_yaml_files
  targets = []
  targets << File.join(ROOT, "_config.yml")
  Dir.glob(File.join(ROOT, "_data", "*.{yml,yaml}")).each { |p| targets << p }
  Dir.glob(File.join(ROOT, ".github", "workflows", "*.{yml,yaml}")).each { |p| targets << p }
  targets.each do |path|
    next unless File.file?(path)

    parse_yaml(read(path), path)
  end
end

def check_front_matter(files)
  files.each do |path|
    r = rel(path)
    next if r.start_with?("_layouts/", "_includes/")
    next if %w[feed.xml search.json robots.txt].include?(r)

    fm = front_matter(path)
    next if fm.nil?

    if fm["title"].to_s.strip.empty? && fm["Researchname"].to_s.strip.empty?
      warn!("front matter 既没有 title 也没有 Researchname：#{r}")
    end
    permalink = fm["permalink"]
    if permalink.is_a?(String) && !permalink.strip.empty? && !permalink.start_with?("/")
      warn!("permalink 建议以 / 开头：#{r} -> #{permalink}")
    end
    if fm.key?("layout") && fm["layout"].is_a?(String) && fm["layout"].strip.empty?
      warn!("layout 为空：#{r}")
    end
  end
end

# ---------------------------------------------------------------- URL 推导

def coerce_date(value)
  return value if value.is_a?(Date) || value.is_a?(Time)

  Date.parse(value.to_s)
rescue StandardError
  nil
end

def categories_of(fm)
  cats = Array(fm["categories"]) + Array(fm["category"])
  cats.map { |c| c.to_s.strip }.reject(&:empty?).uniq
end

def slug_for(path)
  base = File.basename(path, ".*")
  base = base.sub(/\A\d{4}-\d{1,2}-\d{1,2}-/, "")
  base.sub(/\.+\z/, "")
end

def normalize_url(url)
  s = url.to_s.strip
  s = s.split("#").first.to_s.split("?").first.to_s
  s = "/#{s}" unless s.start_with?("/")
  s.gsub(%r{/+}, "/")
end

def post_file_date(path)
  return nil unless rel(path).start_with?("_posts/")

  m = File.basename(path).match(/\A(\d{4})-(\d{1,2})-(\d{1,2})-/)
  return nil unless m

  Date.new(m[1].to_i, m[2].to_i, m[3].to_i)
rescue ArgumentError
  nil
end

def fill_template(tpl, path, fm)
  r = rel(path)
  date = coerce_date(fm["date"]) || post_file_date(path)
  cats = categories_of(fm)
  slug = slug_for(path)
  doc_path =
    if r.start_with?("_document/")
      r.sub(%r{\A_document/}, "").sub(/\.[^.\/]+\z/, "")
    else
      r.sub(%r{\A_posts/}, "").sub(/\.[^.\/]+\z/, "")
    end

  out = tpl.to_s.dup
  out = out.gsub(":categories", cats.join("/"))
  out = out.gsub(":year", date ? date.strftime("%Y") : "")
  out = out.gsub(":month", date ? date.strftime("%m") : "")
  out = out.gsub(":day", date ? date.strftime("%d") : "")
  out = out.gsub(":hour", date ? date.strftime("%H") : "")
  out = out.gsub(":minute", date ? date.strftime("%M") : "")
  out = out.gsub(":second", date ? date.strftime("%S") : "")
  out = out.gsub(":title", slug)
  out = out.gsub(":name", File.basename(path, ".*"))
  out = out.gsub(":collection", "document")
  out = out.gsub(":path", doc_path)
  out = out.gsub(":output_ext", File.extname(path))
  normalize_url(out)
end

def static_page_url(path)
  r = rel(path)
  ext = File.extname(r)
  base = File.basename(r, ext)
  dir = File.dirname(r)
  dir = "" if dir == "."
  out_ext = %w[.md .markdown].include?(ext.downcase) ? ".html" : ext

  if base == "index"
    normalize_url("/#{dir.empty? ? '' : "#{dir}/"}")
  else
    normalize_url("/#{dir.empty? ? '' : "#{dir}/"}#{base}#{out_ext}")
  end
end

def page_url_for(path, fm, config)
  permalink = fm["permalink"]
  return normalize_url(permalink) if permalink.is_a?(String) && !permalink.strip.empty?

  r = rel(path)
  if r.start_with?("_posts/")
    fill_template(config["permalink"] || "/:categories/:year/:month/:day/:title/", path, fm)
  elsif r.start_with?("_document/")
    tpl = config.dig("collections", "document", "permalink") || "/:collection/:path/"
    fill_template(tpl, path, fm)
  else
    static_page_url(path)
  end
end

def build_url_map(files, config)
  urls = {}
  files.each do |path|
    fm = front_matter(path)
    next if fm.nil?

    url = page_url_for(path, fm, config)
    next if url.nil? || url.empty?

    (urls[url] ||= []) << rel(path)
  end
  urls
end

def check_duplicate_permalinks(url_map)
  url_map.each do |url, sources|
    next if sources.size <= 1

    if url == "/"
      fail!("多个源同时声明根路径 /：#{sources.join(' , ')}（会互相覆盖首页）")
    else
      fail!("permalink 冲突 #{url}：#{sources.join(' , ')}")
    end
  end

  if url_map.key?("/")
    info("根路径 / 来自 #{url_map['/'].join(' , ')}")
  else
    fail!("没有任何源声明根路径 /：站点将没有首页（检查 index.html / _primaryindex/index.html 的 permalink）")
  end
end

# ---------------------------------------------------------------- 链接检查

def strip_code(text, markdown)
  t = text.gsub(/<!--.*?-->/m, " ")
  t = t.gsub(%r{<script\b.*?</script\s*>}mi, " ")
  t = t.gsub(%r{<style\b.*?</style\s*>}mi, " ")
  t = t.gsub(/\{%-?\s*raw\s*-?%\}.*?\{%-?\s*endraw\s*-?%\}/m, " ")
  return t unless markdown

  t = t.gsub(/^```.*?^```/m, "\n")
  t = t.gsub(/^\[comment\]:.*$/i, " ")
  t.gsub(/`[^`\n]*`/, " ")
end

HTML_TAG_RE = /<[a-z][a-z0-9:-]*\b(?:"[^"]*"|'[^']*'|[^'">])*>/im.freeze
ATTR_LINK_RE = /\b(?:href|src|poster|action|data-src)\s*=\s*(?:"([^"]*)"|'([^']*)')/i.freeze
SRCSET_RE = /\bsrcset\s*=\s*(?:"([^"]*)"|'([^']*)')/i.freeze

def extract_html_links(text)
  links = []
  text.scan(HTML_TAG_RE) do
    tag = Regexp.last_match(0)
    tag.scan(ATTR_LINK_RE) { |dq, sq| links << (dq || sq).to_s }
    tag.scan(SRCSET_RE) do |dq, sq|
      (dq || sq).to_s.split(",").each do |part|
        candidate = part.strip.split(/\s+/).first
        links << candidate.to_s
      end
    end
  end
  links
end

# 只从真实 HTML 标签取属性；markdown 源文件另扫 ](url)。
# 这样转义后的代码示例（&lt;a href=...）与脚本字符串不会被误当成链接。
def extract_links(text, markdown: false)
  links = extract_html_links(text)
  if markdown
    text.scan(/\]\(\s*([^)\s]+)(?:\s+"[^"]*")?\s*\)/) { |m| links << m[0] }
  end
  links
end

def internal_link?(target)
  return false if target.nil?

  t = target.to_s.strip
  return false if t.empty?
  return false if t.start_with?("#")
  return false if t =~ %r{\A(?:[a-z][a-z0-9+.-]*:|//)}i

  true
end

def skippable_link?(target)
  t = target.to_s
  t.include?("{{") || t.include?("{%") || t.include?("...") || t.include?("<") ||
    t.include?("{") || t.include?("}") ||
    t.include?("%7B") || t.start_with?("/#")
end

def url_variants(target)
  base = normalize_url(target)
  out = [base]
  out << base.sub(%r{/\z}, "") unless base == "/"
  out << (base.end_with?("/") ? base : "#{base}/")
  out << "#{base}.html" unless base.end_with?(".html")
  out << base.sub(/\.html\z/, "") if base.end_with?(".html")
  begin
    out << CGI.unescape(base)
  rescue StandardError
    # 非法百分号序列忽略
  end
  out.compact.uniq
end

def built_url_set(dest)
  return nil if dest.nil? || !File.directory?(dest)

  set = Set.new
  Dir.glob(File.join(dest, "**", "*"), File::FNM_DOTMATCH).each do |p|
    next unless File.file?(p)

    r = p.sub(%r{\A#{Regexp.escape(dest)}/}, "")
    set << "/#{r}"
    set << "/#{r.sub(%r{index\.html\z}, '')}" if r.end_with?("index.html")
  end
  set
end

def resolve_in_dest(dest, target)
  path = target.to_s.split("#").first.to_s.split("?").first.to_s
  return true if path.empty?

  variants = [path]
  begin
    variants << CGI.unescape(path)
  rescue StandardError
    # ignore
  end

  variants.each do |v|
    v = "/#{v}" unless v.start_with?("/")
    candidates =
      if v.end_with?("/")
        [File.join(dest, v, "index.html")]
      else
        [File.join(dest, v), File.join(dest, "#{v}.html"), File.join(dest, v, "index.html")]
      end
    return true if candidates.any? { |c| File.file?(c) }
  end
  false
end

def check_links_in_source(path, text, url_map, dest_paths)
  markdown = %w[.md .markdown].include?(File.extname(path).downcase)
  body = strip_code(text, markdown)

  extract_links(body, markdown: markdown).each do |raw|
    target = raw.to_s.strip
    next unless internal_link?(target)
    next if skippable_link?(target)

    if target.start_with?("/")
      ok = url_variants(target).any? do |v|
        url_map.key?(v) ||
          File.file?(File.join(ROOT, v.sub(%r{\A/}, ""))) ||
          (dest_paths && dest_paths.include?(v))
      end
      fail!("内链无法解析：#{rel(path)} -> #{target}") unless ok
    else
      src_dir = File.dirname(path)
      candidates = [File.expand_path(target, src_dir), File.expand_path(target, ROOT)]
      ok = candidates.any? { |c| File.file?(c) }
      warn!("相对链接未能在仓库中确认：#{rel(path)} -> #{target}") unless ok
    end
  end

  if body =~ /\bhref\s*=\s*["']\s*["']/i
    fail!("存在空 href：#{rel(path)}")
  end
  if body =~ /\btarget\s*=\s*["']blank["']/i
    fail!("target=\"blank\" 拼写错误（应为 _blank）：#{rel(path)}")
  end
end

# ---------------------------------------------------------------- Liquid 平衡

LIQUID_OPEN = %w[if unless for case capture comment raw tablerow ifchanged].freeze
LIQUID_CLOSE = %w[endif endunless endfor endcase endcapture endcomment endraw endtablerow endifchanged].freeze
LIQUID_MIDDLE = %w[else elsif when break continue].freeze

def liquid_scan_text(text, markdown)
  t = text.dup
  t = t.gsub(/^```.*?^```/m, "\n") if markdown
  t = t.gsub(/`[^`\n]*`/, " ")
  t = t.gsub(/\{%-?\s*raw\s*-?%\}.*?\{%-?\s*endraw\s*-?%\}/m, " ")
  t = t.gsub(/\{%-?\s*comment\s*-?%\}.*?\{%-?\s*endcomment\s*-?%\}/m, " ")
  t
end

def check_liquid(path, text)
  markdown = %w[.md .markdown].include?(File.extname(path).downcase)
  body = liquid_scan_text(text, markdown)
  stack = []

  body.scan(/\{%-?\s*(\w+).*?-?%\}/m) do
    m = Regexp.last_match
    name = m[1].downcase
    line = body[0, m.begin(0)].count("\n") + 1

    if LIQUID_OPEN.include?(name)
      stack << [name, line]
    elsif LIQUID_CLOSE.include?(name)
      expected = name.sub("end", "")
      if stack.empty?
        fail!("Liquid 标签不匹配：#{rel(path)} 第 #{line} 行 {% #{name} %} 没有对应的 {% #{expected} %}")
      else
        open_name, open_line = stack.pop
        if open_name != expected
          fail!("Liquid 标签不匹配：#{rel(path)} 第 #{open_line} 行 {% #{open_name} %} 被第 #{line} 行 {% #{name} %} 关闭")
        end
      end
    elsif LIQUID_MIDDLE.include?(name)
      top = stack.last
      if top.nil? || !%w[if unless for case].include?(top[0])
        fail!("Liquid {% #{name} %} 缺少外层块：#{rel(path)} 第 #{line} 行")
      elsif name == "elsif" && top[0] != "if"
        fail!("Liquid {% elsif %} 只能出现在 {% if %} 内：#{rel(path)} 第 #{line} 行")
      elsif name == "when" && top[0] != "case"
        fail!("Liquid {% when %} 只能出现在 {% case %} 内：#{rel(path)} 第 #{line} 行")
      end
    end
  end

  stack.each do |name, line|
    fail!("Liquid 块未闭合：#{rel(path)} 第 #{line} 行 {% #{name} %}")
  end
end

# ---------------------------------------------------------------- 数据文件引用

def check_data_refs(files)
  referenced = Set.new
  files.each do |path|
    text = read(path)
    # 注释与 raw 示例里的引用不算真实依赖（例如 usage 文档的示例代码、include 注释）
    text = text.gsub(/\{%-?\s*comment\s*-?%\}.*?\{%-?\s*endcomment\s*-?%\}/m, " ")
    text = text.gsub(/\{%-?\s*raw\s*-?%\}.*?\{%-?\s*endraw\s*-?%\}/m, " ")
    text.scan(/site\.data\.([A-Za-z0-9_-]+)/) { |m| referenced << m[0] }
    text.scan(/site\.data\[["']([^"']+)["']\]/) { |m| referenced << m[0] }
  end

  referenced.each do |name|
    candidates = %w[yml yaml json csv].map { |e| File.join(ROOT, "_data", "#{name}.#{e}") }
    # 支持 _data/downloads/、_data/verify/ 这类嵌套目录（site.data.downloads.ubuntu-2204）
    dir_candidate = File.join(ROOT, "_data", name)
    next if candidates.any? { |c| File.file?(c) } || File.directory?(dir_candidate)

    fail!("模板引用了不存在的数据文件：site.data.#{name}（缺少 _data/#{name}.yml|yaml|json|csv 或 _data/#{name}/ 目录）")
  end
end

# ---------------------------------------------------------------- 密钥 / 禁入路径 / 体积

SECRET_PATTERNS = [
  [/gh[pousr]_[A-Za-z0-9]{20,}/, "GitHub token"],
  [/github_pat_[A-Za-z0-9_]{20,}/, "GitHub fine-grained PAT"],
  [/AKIA[0-9A-Z]{16}/, "AWS access key id"],
  [/-----BEGIN (?:RSA |OPENSSH |EC |DSA |PGP )?PRIVATE KEY-----/, "私钥"],
  [/xox[baprs]-[A-Za-z0-9-]{10,}/, "Slack token"],
  [/AIza[0-9A-Za-z_-]{35}/, "Google API key"],
  [/sk-[A-Za-z0-9]{20,}/, "OpenAI 风格密钥"]
].freeze

GENERIC_SECRET = /(?i)\b(?:password|passwd|secret|token|api[_-]?key|access[_-]?key)\b\s*[:=]\s*["']([^"'\n]{12,})["']/.freeze

def placeholder?(value)
  v = value.to_s
  return true if v.include?("{{") || v.include?("<") || v.include?("...")
  return true if v =~ /\A(?:x{3,}|\*+|\.+)\z/i
  return true if v =~ /(?:your|example|changeme|placeholder|dummy|redacted|todo|xxx)/i

  false
end

def scan_secrets(text, label, generic)
  SECRET_PATTERNS.each do |re, name|
    next unless text =~ re

    fail!("疑似密钥泄漏（#{name}）：#{label}")
  end
  return unless generic

  text.scan(GENERIC_SECRET) do
    m = Regexp.last_match
    next if placeholder?(m[1])

    warn!("疑似硬编码凭据：#{label} -> #{m[0][0, 60]}")
  end
end

FORBIDDEN_PATH_RE = [
  %r{\A_site/}, %r{\Avendor/}, %r{\Anode_modules/}, %r{\A\.jekyll-cache/},
  %r{\A\.sass-cache/}, %r{\A\.jekyll-metadata/}, %r{\Abin4xin\.github\.io\.wiki/},
  %r{\AGemfile\.lock\z}, %r{\A\.env(?:\..*)?\z}, %r{\A.*\.(?:pem|key|p12|pfx|jks)\z},
  %r{\Aid_(?:rsa|dsa|ecdsa|ed25519)\z}, %r{\A.*\.sqlite3?\z}, %r{\A.*\.log\z}
].freeze

def check_forbidden_paths(files)
  files.each do |f|
    next unless FORBIDDEN_PATH_RE.any? { |re| f =~ re }

    fail!("禁止入库的路径：#{f}")
  end
end

MAX_BYTES = 25 * 1024 * 1024
WARN_BYTES = 5 * 1024 * 1024

def check_large_files(files)
  files.each do |f|
    path = File.join(ROOT, f)
    next unless File.file?(path)

    size = File.size(path)
    if size > MAX_BYTES
      fail!("文件超过 25 MB（#{format('%.1f', size / 1024.0 / 1024)} MB）：#{f}")
    elsif size > WARN_BYTES
      warn!("文件较大（#{format('%.1f', size / 1024.0 / 1024)} MB）：#{f}")
    end
  end
end

def check_config(config)
  if config.key?("exclude")
    ex = Array(config["exclude"]).map(&:to_s)
    required = %w[Gemfile Gemfile.lock node_modules vendor .sass-cache .jekyll-cache .jekyll-metadata]
    missing = required.reject { |r| ex.include?(r) }
    unless missing.empty?
      fail!("_config.yml 的 exclude 会整体替换 Jekyll 默认排除项，缺少：#{missing.join(', ')}" \
            "（曾因此把 Gemfile.lock 与 scripts/ 发布到 gh-pages）")
    end
  else
    info("_config.yml 未自定义 exclude，使用 Jekyll 默认排除项")
  end

  url = config["url"].to_s
  warn!("_config.yml url 不是 https：#{url}") unless url.start_with?("https://")
  warn!("_config.yml url 结尾不应带 /：#{url}") if url.end_with?("/")

  baseurl = config["baseurl"].to_s
  unless baseurl.empty? || (baseurl.start_with?("/") && !baseurl.end_with?("/"))
    warn!("_config.yml baseurl 形态可疑：#{baseurl.inspect}")
  end
end

def check_plugin_syntax
  Dir.glob(File.join(ROOT, "_plugins", "*.rb")).each do |path|
    out = IO.popen(["ruby", "-c", path], err: [:child, :out], &:read)
    status = $?
    next if status && status.success?

    fail!("Ruby 语法错误：#{rel(path)}\n#{out.to_s.lines.first(5).join}")
  end
end

# ---------------------------------------------------------------- 产物断言

LEAK_PATHS = %w[
  Gemfile Gemfile.lock package.json package-lock.json README.md BUILD.md
  scripts vendor node_modules _prompts bin4xin.github.io.wiki
  assets/ga.json assets/metadata assets/svgs assets/sprites
  assets/img/readme-banner.png assets/img/readme-banner2.png
  .jekyll-cache .sass-cache .jekyll-metadata .bundle
].freeze

EMPTY_FILE_ALLOWLIST = %w[.nojekyll].freeze

def check_leaks(dest)
  LEAK_PATHS.each do |p|
    next unless File.exist?(File.join(dest, p))

    fail!("构建产物泄漏内部文件：#{p}")
  end
  Dir.glob(File.join(dest, "**", "Gemfile*")).each do |p|
    fail!("构建产物泄漏内部文件：#{rel_dest(dest, p)}")
  end
end

def rel_dest(dest, path)
  path.sub(%r{\A#{Regexp.escape(dest)}/}, "")
end

def check_empty_files(dest)
  Dir.glob(File.join(dest, "**", "*"), File::FNM_DOTMATCH).each do |p|
    next unless File.file?(p)
    next if File.size(p) > 0
    next if EMPTY_FILE_ALLOWLIST.include?(File.basename(p))

    fail!("构建产物存在空文件：#{rel_dest(dest, p)}")
  end
end

def check_cname(dest)
  path = File.join(dest, "CNAME")
  return unless File.exist?(path)

  content = File.read(path).to_s.strip
  if content.empty?
    fail!("产物中的 CNAME 为空（GitHub Pages 会认为自定义域无效）")
  elsif content !~ /\A[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)*\z/
    fail!("产物中的 CNAME 不是合法域名：#{content.inspect}")
  end
end

def check_root_page(dest)
  path = File.join(dest, "index.html")
  unless File.file?(path)
    fail!("产物缺少根首页 index.html")
    return
  end
  html = read(path)
  fail!("根首页内容异常（缺少 <html>）：index.html") unless html =~ /<html[\s>]/i
  fail!("根首页缺少 </html>：index.html") unless html =~ %r{</html\s*>}i
end

RFC822_RE = /\A(?:Mon|Tue|Wed|Thu|Fri|Sat|Sun), \d{2} (?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) \d{4} \d{2}:\d{2}:\d{2} [+-]\d{4}\z/.freeze

def check_feed(dest)
  path = File.join(dest, "feed.xml")
  unless File.file?(path)
    fail!("产物缺少 feed.xml")
    return
  end
  text = read(path)
  if text.gsub(/<!--.*?-->/m, " ").include?("[MORE]")
    fail!("feed.xml 中仍存在字面量 [MORE]（description 截断失效）")
  end

  unless REXML_AVAILABLE
    warn!("未安装 rexml，feed.xml 只做了文本级检查")
    return
  end

  begin
    doc = REXML::Document.new(text)
  rescue StandardError => e
    fail!("feed.xml 不是合法 XML：#{e.class}: #{e.message}")
    return
  end

  items = doc.elements.to_a("//item")
  fail!("feed.xml 没有任何 <item>") if items.empty?
  items.each_with_index do |item, idx|
    pub = item.elements["pubDate"]&.text.to_s.strip
    fail!("feed.xml 第 #{idx + 1} 个 item 缺少合法 RFC-822 pubDate：#{pub.inspect}") unless pub =~ RFC822_RE
    guid = item.elements["guid"]&.text.to_s.strip
    fail!("feed.xml 第 #{idx + 1} 个 item 缺少 guid") if guid.empty?
    desc = item.elements["description"]&.text.to_s.strip
    warn!("feed.xml 第 #{idx + 1} 个 item 的 description 为空") if desc.empty?
  end
end

def check_search_json(dest)
  path = File.join(dest, "search.json")
  unless File.file?(path)
    fail!("产物缺少 search.json")
    return
  end

  begin
    data = JSON.parse(read(path))
  rescue JSON::ParserError => e
    fail!("search.json 不是合法 JSON：#{e.message}")
    return
  end

  unless data.is_a?(Array)
    fail!("search.json 顶层必须是数组")
    return
  end
  fail!("search.json 为空数组") if data.empty?

  data.each_with_index do |entry, idx|
    unless entry.is_a?(Hash)
      fail!("search.json 第 #{idx + 1} 项不是对象")
      next
    end
    fail!("search.json 第 #{idx + 1} 项缺少 url") if entry["url"].to_s.strip.empty?
    warn!("search.json 第 #{idx + 1} 项缺少 title：#{entry['url']}") if entry["title"].to_s.strip.empty?
    warn!("search.json 第 #{idx + 1} 项 category 为空：#{entry['url']}") if entry["category"].to_s.strip.empty?

    content = entry["content"].to_s
    next if content.empty?

    begin
      decoded = Base64.strict_decode64(content)
      begin
        JSON.parse(decoded)
      rescue JSON::ParserError
        warn!("search.json 第 #{idx + 1} 项 content 解码后不是 JSON 字符串（检索可能失效）：#{entry['url']}")
      end
    rescue ArgumentError
      fail!("search.json 第 #{idx + 1} 项 content 不是合法 base64：#{entry['url']}")
    end
  end
end

def check_sitemap(dest, config)
  path = File.join(dest, "sitemap.xml")
  unless File.file?(path)
    fail!("产物缺少 sitemap.xml（jekyll-sitemap 未生效？）")
    return
  end
  text = read(path)
  site_url = config["url"].to_s
  unless site_url.empty? || text.include?(site_url)
    fail!("sitemap.xml 未包含站点 url #{site_url}")
  end
  warn!("sitemap.xml 中包含 /404") if text.include?("/404")

  return unless REXML_AVAILABLE

  begin
    REXML::Document.new(text)
  rescue StandardError => e
    fail!("sitemap.xml 不是合法 XML：#{e.class}: #{e.message}")
  end
end

def check_html_sanity(dest)
  missing_noopener = []

  Dir.glob(File.join(dest, "**", "*.html")).each do |path|
    r = rel_dest(dest, path)
    html = read(path)
    plain = strip_code(html, false)

    fail!("缺少 <!DOCTYPE html>：#{r}") unless html =~ /\A\s*<!DOCTYPE html>/i
    fail!("<html> 缺少 lang 属性：#{r}") unless html =~ /<html[^>]*\blang\s*=/i

    %w[html head body].each do |tag|
      open_count = html.scan(/<#{tag}[\s>]/i).size
      close_count = html.scan(%r{</#{tag}\s*>}i).size
      next if open_count == 1 && close_count == 1

      fail!("<#{tag}> 数量异常（open=#{open_count} close=#{close_count}）：#{r}")
    end

    fail!("存在空 href：#{r}") if plain =~ /\bhref\s*=\s*["']\s*["']/i
    fail!("target=\"blank\" 拼写错误：#{r}") if plain =~ /\btarget\s*=\s*["']blank["']/i

    plain.scan(/<a\b[^>]*>/i) do |tag|
      next unless tag =~ /\btarget\s*=\s*["']_blank["']/i

      value = ""
      if tag =~ /\brel\s*=\s*(?:"([^"]*)"|'([^']*)')/i
        value = (Regexp.last_match(1) || Regexp.last_match(2)).to_s
      end
      missing_noopener << r unless value.include?("noopener")
    end
  end

  return if missing_noopener.empty?

  warn!("target=_blank 缺少 rel=noopener：#{missing_noopener.uniq.size} 个页面" \
        "（例如 #{missing_noopener.uniq.first(3).join(', ')}）")
end

def strip_css(css)
  t = css.gsub(%r{/\*.*?\*/}m, " ")
  t = t.gsub(/"(?:\\.|[^"\\])*"/m, '""')
  t.gsub(/'(?:\\.|[^'\\])*'/m, "''")
end

def check_css_balance(dest)
  Dir.glob(File.join(dest, "**", "*.css")).each do |path|
    stripped = strip_css(read(path))
    open_count = stripped.count("{")
    close_count = stripped.count("}")
    next if open_count == close_count

    fail!("CSS 花括号不平衡（{=#{open_count} }=#{close_count}）：#{rel_dest(dest, path)}")
  end
end

def check_flipclock(dest)
  path = File.join(dest, "assets", "flipclock", "flipclock.css")
  return unless File.file?(path)

  css = read(path)
  return if css.include?("flip-clock-wrapper")

  fail!("flipclock.css 被裁剪掉了 .flip-clock-wrapper（/time 页翻牌时钟会失去样式）")
end

def check_output_links(dest)
  broken = {}
  Dir.glob(File.join(dest, "**", "*.html")).each do |path|
    page = rel_dest(dest, path)
    html = read(path)
    body = strip_code(html, false)
    page_dir = File.dirname(path)

    extract_links(body, markdown: false).each do |raw|
      target = raw.to_s.strip
      next unless internal_link?(target)
      next if skippable_link?(target)

      ok =
        if target.start_with?("/")
          resolve_in_dest(dest, target)
        else
          candidate = File.expand_path(target.split("#").first.to_s.split("?").first.to_s, page_dir)
          File.file?(candidate) || resolve_in_dest(dest, "/#{target.sub(%r{\A\./}, '')}")
        end

      next if ok

      (broken[target] ||= []) << page
    end
  end

  broken.sort_by { |_, pages| -pages.size }.first(25).each do |target, pages|
    fail!("产物内链 404：#{target}（出现在 #{pages.size} 个页面，例如 #{pages.first(3).join(', ')}）")
  end
  info("产物内链检查：#{broken.size} 个无法解析的目标") unless broken.empty?
end

def check_output_secrets(dest)
  Dir.glob(File.join(dest, "**", "*.{html,css,js,json,xml,txt}")).each do |path|
    text = read(path)
    SECRET_PATTERNS.each do |re, name|
      next unless text =~ re

      fail!("产物中疑似泄漏密钥（#{name}）：#{rel_dest(dest, path)}")
    end
  end
end

def check_permalink_coverage(dest, config)
  url_map = build_url_map(content_files, config)
  missing = {}
  url_map.each do |url, sources|
    next if resolve_in_dest(dest, url)

    (missing[url] ||= []).concat(sources)
  end
  missing.first(25).each do |url, sources|
    fail!("源文件声明了 URL 但产物中不存在：#{url}（#{sources.join(' , ')}）")
  end
  info("permalink 覆盖：#{url_map.size} 个 URL，#{missing.size} 个缺失")
end

# ---------------------------------------------------------------- 子命令

def cmd_repo(dest)
  config = load_config
  check_config(config)
  check_yaml_files

  tracked = tracked_files
  check_forbidden_paths(tracked)
  check_large_files(tracked)
  check_plugin_syntax

  files = content_files
  check_front_matter(files)

  url_map = build_url_map(files, config)
  check_duplicate_permalinks(url_map)

  dest_paths = built_url_set(dest)
  info("参考已有构建产物 #{dest} 辅助内链判定") if dest_paths

  files.each do |path|
    text = read(path)
    check_links_in_source(path, text, url_map, dest_paths)
  end

  template_files.each do |path|
    check_liquid(path, read(path))
  end
  check_data_refs(template_files + files)

  scope = code_files.map { |p| rel(p) }.to_set
  tracked.each do |f|
    path = File.join(ROOT, f)
    next unless File.file?(path)
    next if File.size(path) > 2 * 1024 * 1024

    text = read(path)
    next if text.include?("\u0000")

    scan_secrets(text, f, scope.include?(f))
  end
end

def cmd_staged(files, dest)
  config = load_config
  list = files.empty? ? staged_files : files
  if list.empty?
    info("暂存区没有新增/修改文件，跳过增量检查")
    return
  end
  info("增量检查 #{list.size} 个文件")

  check_forbidden_paths(list)
  check_large_files(list)

  staged_content = list.select { |f| CONTENT_EXT.include?(File.extname(f).downcase) }
  staged_content.each do |f|
    path = File.join(ROOT, f)
    next unless File.file?(path)

    fm = front_matter(path)
    next if fm.nil?

    if fm["title"].to_s.strip.empty? && fm["Researchname"].to_s.strip.empty?
      warn!("front matter 既没有 title 也没有 Researchname：#{f}")
    end
  end

  %w[_config.yml].each do |f|
    next unless list.include?(f)

    parse_yaml(read(File.join(ROOT, f)), f)
  end
  list.each do |f|
    next unless f.start_with?("_data/", ".github/workflows/")
    next unless %w[.yml .yaml].include?(File.extname(f).downcase)
    next unless File.file?(File.join(ROOT, f))

    parse_yaml(read(File.join(ROOT, f)), f)
  end

  list.each do |f|
    next unless f.start_with?("_plugins/") && f.end_with?(".rb")

    path = File.join(ROOT, f)
    next unless File.file?(path)

    out = IO.popen(["ruby", "-c", path], err: [:child, :out], &:read)
    status = $?
    next if status && status.success?

    fail!("Ruby 语法错误：#{f}\n#{out.to_s.lines.first(5).join}")
  end

  # 冲突检测必须看全仓库：新增 permalink 可能与既有页面撞车
  files = content_files
  url_map = build_url_map(files, config)
  check_duplicate_permalinks(url_map)

  dest_paths = built_url_set(dest)
  staged_content.each do |f|
    path = File.join(ROOT, f)
    next unless File.file?(path)

    text = read(path)
    check_links_in_source(path, text, url_map, dest_paths)
    next if f.start_with?("_posts/", "_document/")

    check_liquid(path, text)
  end

  diff = staged_added_text(list)
  unless diff.empty?
    added = diff.lines.select { |l| l.start_with?("+") && !l.start_with?("+++") }.join
    # 只扫本次新增行：历史内容里的示例凭据不该反复挡提交。
    # 高置信模式（token/私钥/AWS key）一律 FAIL；形如 password = "..." 的只 WARN。
    scan_secrets(added, "暂存区新增行", true)
  end
end

def cmd_output(dest, config)
  unless File.directory?(dest)
    fail!("构建产物目录不存在：#{dest}")
    return
  end

  check_leaks(dest)
  check_empty_files(dest)
  check_cname(dest)
  check_root_page(dest)
  check_feed(dest)
  check_search_json(dest)
  check_sitemap(dest, config)
  check_html_sanity(dest)
  check_css_balance(dest)
  check_flipclock(dest)
  check_output_links(dest)
  check_output_secrets(dest)
  check_permalink_coverage(dest, config)
end

def finish
  puts
  puts "==== 门禁结论：FAIL #{FAILURES.size} / WARN #{WARNINGS.size} ===="
  if FAILURES.empty?
    puts "通过"
    exit 0
  end
  puts "未通过，问题清单："
  FAILURES.each_with_index { |msg, i| puts "  #{i + 1}. #{msg}" }
  exit 1
end

def main(argv)
  cmd = argv.shift
  case cmd
  when "repo"
    dest = argv.shift
    cmd_repo(dest)
  when "staged"
    dest = nil
    if argv.first == "--dest"
      argv.shift
      dest = argv.shift
    end
    cmd_staged(argv, dest)
  when "output"
    dest = argv.shift
    fail!("output 子命令需要产物目录") if dest.nil?
    config = load_config
    cmd_output(dest, config)
  else
    warn!("未知子命令：#{cmd.inspect}（可选 repo / staged / output）")
    exit 2
  end
  finish
end

main(ARGV) if $PROGRAM_NAME == __FILE__
