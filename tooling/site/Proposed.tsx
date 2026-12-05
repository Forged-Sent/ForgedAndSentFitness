import { QuartzComponent, QuartzComponentConstructor } from "../quartz/components/types"
import { QuartzTransformerPlugin } from "../quartz/plugins/types"
import rehypeSanitize, { defaultSchema } from "rehype-sanitize"
import { visit } from "unist-util-visit"
import { Root } from "hast"

// Pages that carry words typed by people outside a merged pull request: proposed
// documents, and the Decide page with the team's answers. Both get the same treatment.
export const untrusted = (slug?: string) =>
  !!slug && (slug.startsWith("proposed/") || slug === "decide" || slug.startsWith("decide/"))

export const ProposedSafety: QuartzTransformerPlugin = () => ({
  name: "ProposedSafety",
  markdownPlugins() {
    return [() => (tree, file) => {
      if (!untrusted(file.data.slug)) return
      // Proposed diagrams remain source code; they never reach Mermaid's runtime.
      visit(tree, "code", (node) => { if (node.lang === "mermaid") node.lang = "text" })
    }]
  },
})

export const SanitizeProposed: QuartzTransformerPlugin = () => ({
  name: "SanitizeProposed",
  htmlPlugins() {
    // The default global allowlist includes legacy form attributes even on
    // non-form elements. A read-only proposal has no use for those attributes.
    const formAttributes = new Set(["action", "method", "encType", "form", "formAction", "formMethod", "formEncType", "formTarget"])
    const sanitize = rehypeSanitize({
      ...defaultSchema,
      attributes: Object.fromEntries(Object.entries(defaultSchema.attributes ?? {}).map(([tag, rules]) =>
        [tag, rules.filter((rule) => !formAttributes.has(Array.isArray(rule) ? rule[0] : rule))])),
    })
    return [() => (tree: Root, file) => {
      if (!untrusted(file.data.slug)) return
      // OFM has already parsed body tags. Keep proposed tags as readable text,
      // without adding unapproved pages to shared tag listings or search tags.
      if (file.data.frontmatter) file.data.frontmatter.tags = []
      file.data.links = file.data.links?.filter((slug) => !slug.startsWith("tags/"))
      visit(tree, "element", (node) => {
        const classes = node.properties.className
        if (node.tagName === "a" && Array.isArray(classes) && classes.includes("tag-link")) {
          node.tagName = "span"
          delete node.properties.href
        }
      })
      const clean = sanitize(tree)
      // Default sanitation prefixes IDs to prevent DOM clobbering. Keep local
      // heading links and Quartz's table of contents pointed at those safe IDs.
      visit(clean, "element", (node) => {
        const href = node.properties.href
        if (typeof href === "string" && href.startsWith("#"))
          node.properties.href = "#user-content-" + href.slice(1)
      })
      if (file.data.toc) file.data.toc = file.data.toc.map((item) => ({ ...item, slug: "user-content-" + item.slug }))
      return clean
    }]
  },
})

export default (() => {
  const Banner: QuartzComponent = ({ fileData }) => {
    const match = fileData.slug?.match(/^proposed\/pr-(\d+)\//)
    if (!match) return <></>
    return <aside class="proposal-banner" role="note">Proposed in pull request #{match[1]}. Not approved. Not on main.
      {" "}<a href={`https://github.com/Forged-Sent/ForgedAndSentFitness/pull/${match[1]}`}>Review pull request</a></aside>
  }
  Banner.css = ".proposal-banner{border:2px solid var(--secondary);padding:1rem;margin:1rem 0;font-weight:600}"
  return Banner
}) satisfies QuartzComponentConstructor
