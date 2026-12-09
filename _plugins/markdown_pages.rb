# frozen_string_literal: true

require "nokogiri"
require "reverse_markdown"

# Publishes a Markdown copy of every content page next to its HTML:
#
#   /                 -> /index.md
#   /blog/kamal-2     -> /blog/kamal-2.md
#   /some/dir/        -> /some/dir/index.md
#
# The Markdown is not a second copy of the content. It is converted, at build
# time, from the same body Jekyll renders into the page's layout, so the two
# can't drift apart. GitHub Pages serves `.md` files as
# `text/markdown; charset=utf-8`.
#
# Set `markdown_copy: false` in a page's front matter to leave it out. Redirect
# pages are always left out.
module MarkdownPages
  # Markup that means nothing outside a browser.
  DROP = "script, style, noscript, template, svg, form, button, input, select, textarea, [aria-hidden='true']"

  # Code blocks carry their language as `language-ruby` on the `<pre>` or its
  # `<code>`; reverse_markdown only looks for `highlight-ruby` on the parent.
  class Pre < ReverseMarkdown::Converters::Pre
    private
      def language(node)
        [ node, node.at_css("> code") ].compact.map { |el| el["class"].to_s[/language-([\w+-]+)/, 1] }.compact.first || super
      end
  end
  ReverseMarkdown::Converters.register :pre, Pre.new

  # Layout blocks reverse_markdown doesn't know: keep them apart like a `<div>`.
  %i[ header footer nav section main aside ].each do |tag|
    ReverseMarkdown::Converters.register tag, ReverseMarkdown::Converters::Div.new
  end

  # Definition lists (the home page's projects) become a bulleted list.
  class Dl < ReverseMarkdown::Converters::Base
    def convert(node, state = {})
      "\n#{treat_children(node, state)}\n\n"
    end
  end

  class Dt < ReverseMarkdown::Converters::Base
    def convert(node, state = {})
      "\n- #{treat_children(node, state).strip}"
    end
  end

  class Dd < ReverseMarkdown::Converters::Base
    def convert(node, state = {})
      " — #{treat_children(node, state).strip}"
    end
  end
  ReverseMarkdown::Converters.register :dl, Dl.new
  ReverseMarkdown::Converters.register :dt, Dt.new
  ReverseMarkdown::Converters.register :dd, Dd.new

  INLINE = ReverseMarkdown::Converters::Text::INLINE_ELEMENTS.map(&:to_s)

  module_function

  def bodies
    @bodies ||= {}.compare_by_identity
  end

  def eligible?(doc)
    doc.write? && doc.output_ext == ".html" &&
      doc.data["layout"] != "redirect" && doc.data["markdown_copy"] != false
  end

  def markdown_url(url)
    url = url.delete_suffix(".html")
    url.end_with?("/") ? "#{url}index.md" : "#{url}.md"
  end

  def render(doc, body)
    site = doc.site
    html = Nokogiri::HTML5.fragment(body)
    html.css(DROP).each(&:remove)
    html.css("iframe[src]").each do |iframe|
      link = Nokogiri::XML::Node.new("a", html.document)
      link["href"] = iframe["src"]
      link.content = iframe["title"] || "Video"
      iframe.replace(Nokogiri::XML::Node.new("p", html.document).tap { |p| p << link })
    end
    collapse_whitespace(html)
    absolutize(html, site)

    markdown = ReverseMarkdown.convert(html.to_html, github_flavored: true, unknown_tags: :bypass, tag_border: "")
    [ *header(doc, html), markdown.strip ].join("\n\n").gsub(/(?<=\S) $/, "").gsub(/\n{3,}/, "\n\n") + "\n"
  end

  # What the layout adds around the body: title, date, featured image or video.
  def header(doc, html)
    lines = []
    lines << doc.data["date"].strftime("%B %-d, %Y") if doc.respond_to?(:collection) && doc.collection.label == "posts"
    lines << "# #{doc.data['title']}" if doc.data["title"] && !html.at_css("h1")
    if (image = doc.data["featured_image"])
      lines << "![#{doc.data['featured_image_alt'] || doc.data['title']}](#{absolute(image, doc.site)})"
    elsif (video = doc.data["youtube_embed"])
      lines << "[Watch the video](#{video})"
    end
    lines
  end

  # Formatted templates put newlines between inline elements, which HTML
  # renders as a space but reverse_markdown drops.
  def collapse_whitespace(html)
    html.xpath(".//text()[not(ancestor::pre)]").each do |text|
      next unless text.content.match?(/\A\s*\n\s*\z/)
      next unless [ text.previous_sibling, text.next_sibling ].all? { |node| INLINE.include?(node&.name) }

      text.content = " "
    end
  end

  def absolutize(html, site)
    html.css("[href], [src]").each do |node|
      attr = node["href"] ? "href" : "src"
      node[attr] = absolute(node[attr], site)
    end
  end

  def absolute(url, site)
    return url unless url.start_with?("/") && !url.start_with?("//")

    "#{site.config['url']}#{site.baseurl}#{url}"
  end

  # Jekyll writes a Page to `dest + url`, appending `output_ext` unless the path
  # already ends with it.
  class Page < Jekyll::PageWithoutAFile
    def initialize(site, url, markdown)
      super(site, site.source, File.dirname(url), File.basename(url))
      data["permalink"] = url
      data["sitemap"] = false
      self.content = self.output = markdown
    end

    def output_ext
      ".md"
    end
  end
end

Jekyll::Hooks.register :site, :pre_render do
  MarkdownPages.bodies.clear
end

Jekyll::Hooks.register [ :pages, :documents ], :pre_render do |doc, payload|
  next unless MarkdownPages.eligible?(doc)

  doc.data["markdown_url"] = MarkdownPages.markdown_url(doc.url)
  payload["page"]["markdown_url"] = doc.data["markdown_url"]
end

# `content` here is the page's own body, rendered and converted, before the
# layout wraps it.
Jekyll::Hooks.register [ :pages, :documents ], :post_convert do |doc|
  MarkdownPages.bodies[doc] = doc.content if doc.data["markdown_url"]
end

Jekyll::Hooks.register :site, :post_render do |site|
  MarkdownPages.bodies.each do |doc, body|
    site.pages << MarkdownPages::Page.new(site, doc.data["markdown_url"], MarkdownPages.render(doc, body))
  end
end
