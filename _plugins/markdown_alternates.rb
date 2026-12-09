# frozen_string_literal: true

require "fileutils"
require "nokogiri"
require "reverse_markdown"

# Publishes a Markdown copy of every content page next to its HTML, e.g.
# "/" -> "/index.md" and "/blog/foo" -> "/blog/foo.md", and exposes its URL as
# `page.markdown_alternate_url` so the layout can link to it from the <head>.
#
# Markdown sources are published as written (with Liquid rendered). HTML
# sources such as the home page are converted from their rendered body.
#
# A page opts out with `markdown_alternate: false` in its front matter.
module MarkdownAlternates
  SKIPPED_LAYOUTS = [ nil, "none", "redirect" ].freeze
  DROPPED_NODES = "form, script, style, svg, button, [aria-hidden='true'], a img"
  INLINE_NODES = %w[a span time em strong code].freeze
  CARD_NAME = "[class*='__name'], [class*='__title']"

  # Definition lists become "- term — description" bullets.
  class DefinitionList < ReverseMarkdown::Converters::Base
    def convert(node, state = {})
      "\n#{treat_children(node, state)}\n\n"
    end
  end

  class DefinitionTerm < ReverseMarkdown::Converters::Base
    def convert(node, state = {})
      "\n- #{treat_children(node, state).strip}"
    end
  end

  class DefinitionDescription < ReverseMarkdown::Converters::Base
    def convert(node, state = {})
      " — #{treat_children(node, state).strip}"
    end
  end

  %i[section header footer nav main].each do |tag|
    ReverseMarkdown::Converters.register tag, ReverseMarkdown::Converters::Div.new
  end
  ReverseMarkdown::Converters.register :dl, DefinitionList.new
  ReverseMarkdown::Converters.register :dt, DefinitionTerm.new
  ReverseMarkdown::Converters.register :dd, DefinitionDescription.new

  module_function

  def path_for(url)
    path = url.delete_suffix(".html")
    path += "index" if path.end_with?("/")
    "#{path}.md"
  end

  def eligible?(doc)
    doc.output_ext == ".html" &&
      !SKIPPED_LAYOUTS.include?(doc.data["layout"]) &&
      doc.data["markdown_alternate"] != false
  end

  def markdown_source?(doc)
    doc.site.find_converter_instance(Jekyll::Converters::Markdown).matches(doc.extname)
  end

  def render_liquid(doc, payload)
    site = doc.site
    info = {
      registers: { site: site, page: payload["page"] },
      strict_filters: site.config.dig("liquid", "strict_filters"),
      strict_variables: site.config.dig("liquid", "strict_variables")
    }
    site.liquid_renderer.file(doc.path).parse(doc.content).render!(payload, info)
  end

  def from_html(html)
    fragment = Nokogiri::HTML5.fragment(html)
    fragment.css(DROPPED_NODES).each(&:remove)
    flatten_block_links(fragment)
    flatten_list_items(fragment)
    separate_inline_nodes(fragment)

    ReverseMarkdown.convert(fragment.to_html, github_flavored: true, unknown_tags: :bypass)
      .gsub("&nbsp;", " ")
      .gsub(/[ \t]+$/, "")
  end

  # A link wrapped around a whole card becomes a bullet: its name is the link
  # text and the rest of the card follows it. A run of cards becomes a list.
  def flatten_block_links(fragment)
    fragment.css("a").select { |a| a.element_children.any? { |c| c.element_children.any? } }.each do |a|
      name = a.at_css(CARD_NAME)&.remove&.text&.strip || a.element_children.first.remove.text.strip
      a.css(".sr-only").each { |n| n.replace(Nokogiri::XML::Text.new(n.text, fragment.document)) }
      rest = a.xpath(".//text()").map { |t| t.text.split.join(" ") }.reject(&:empty?).join(" · ")
      item = Nokogiri::XML::Node.new("li", fragment.document)
      link = Nokogiri::XML::Node.new("a", fragment.document)
      link["href"] = a["href"]
      link.content = name
      item.add_child(link)
      item.add_child(" — #{rest}") unless rest.empty?
      a.replace(item)
    end
    fragment.css("li").map(&:parent).uniq.each { |list| list.name = "ul" unless %w[ul ol].include?(list.name) }
  end

  # Keeps each list item on one line when its content is split into blocks.
  def flatten_list_items(fragment)
    fragment.css("li div, li p").each do |block|
      block.add_previous_sibling(" ")
      block.replace(block.children)
    end
  end

  # Browsers render the whitespace between inline elements as a space, but
  # reverse_markdown drops any whitespace that is not exactly " ".
  def separate_inline_nodes(fragment)
    fragment.traverse do |node|
      if node.text? && node.content.strip.empty?
        node.content = " " if inline?(node.previous_sibling) && inline?(node.next_sibling)
      elsif inline?(node) && inline?(node.previous_sibling)
        node.add_previous_sibling(" ")
      end
    end
  end

  def inline?(node)
    node&.element? && INLINE_NODES.include?(node.name)
  end

  def compose(doc, body)
    body = body.gsub(doc.site.config["excerpt_separator"].to_s, "") if doc.site.config["excerpt_separator"]
    body = body.strip.gsub(/\n{3,}/, "\n\n")
    header = [ heading(doc), video(doc) ].compact
    [ *header, body ].join("\n\n") + "\n"
  end

  # Pages written in HTML render their own <h1>; Markdown pages get it from
  # the layout, so the copy needs one.
  def heading(doc)
    title = doc.data["title"]
    return unless title
    return if !markdown_source?(doc) && doc.content.match?(/<h1[\s>]/)

    "# #{title.gsub('&nbsp;', ' ')}"
  end

  def video(doc)
    embed = doc.data["youtube_embed"]
    return unless embed

    id = embed.split("/embed/").last.split("?").first
    "Video: https://www.youtube.com/watch?v=#{id}"
  end

  def bodies
    @bodies ||= {}
  end
end

Jekyll::Hooks.register :site, :post_read do |site|
  MarkdownAlternates.bodies.clear
  (site.pages + site.posts.docs).each do |doc|
    next unless MarkdownAlternates.eligible?(doc)

    doc.data["markdown_alternate_url"] = MarkdownAlternates.path_for(doc.url)
  end
end

Jekyll::Hooks.register [ :pages, :documents ], :pre_render do |doc, payload|
  next unless doc.data["markdown_alternate_url"] && MarkdownAlternates.markdown_source?(doc)

  MarkdownAlternates.bodies[doc.data["markdown_alternate_url"]] =
    MarkdownAlternates.render_liquid(doc, payload)
end

Jekyll::Hooks.register [ :pages, :documents ], :post_convert do |doc|
  path = doc.data["markdown_alternate_url"]
  next unless path

  body = MarkdownAlternates.bodies[path] || MarkdownAlternates.from_html(doc.content)
  MarkdownAlternates.bodies[path] = MarkdownAlternates.compose(doc, body)
end

Jekyll::Hooks.register :site, :post_write do |site|
  MarkdownAlternates.bodies.each do |path, markdown|
    file = File.join(site.dest, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, markdown)
  end
end
