import { QuartzTransformerPlugin } from "../quartz/plugins/types"
import { toString } from "mdast-util-to-string"
import { Root } from "mdast"

export const DocumentTitles: QuartzTransformerPlugin = () => ({
  name: "DocumentTitles",
  markdownPlugins() {
    return [() => (tree: Root, file) => {
      const heading = tree.children.findIndex((node) => node.type === "heading" && node.depth === 1)
      if (heading >= 0) {
        // Quartz 4 search inserts index titles with innerHTML. Keep titles plain
        // text, including when an escaped HTML tag is written as heading text.
        const title = toString(tree.children[heading], { includeHtml: false }).replaceAll("<", "‹").replaceAll(">", "›")
        if (file.data.frontmatter) file.data.frontmatter.title = title
      } else if (file.data.frontmatter) {
        if (file.data.slug?.endsWith("WORK-BOARD-VIEW")) file.data.frontmatter.title = "Work board"
        tree.children.unshift({ type: "heading", depth: 1, children: [{ type: "text", value: file.data.frontmatter.title }] })
      }
      if (file.data.frontmatter) file.data.frontmatter.title = file.data.frontmatter.title.replaceAll("<", "‹").replaceAll(">", "›")
      const proposal = file.data.slug?.match(/^proposed\/pr-(\d+)\//)
      if (proposal && file.data.frontmatter)
        file.data.frontmatter.title = `Proposed PR #${proposal[1]}: ${file.data.frontmatter.title}`
    }]
  },
})
