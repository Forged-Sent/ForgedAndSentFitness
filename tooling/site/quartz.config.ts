import { QuartzConfig } from "./quartz/cfg"
import * as Plugin from "./quartz/plugins"
import { ProposedSafety, SanitizeProposed } from "./site/Proposed"
import { DocumentTitles } from "./site/Titles"

const config: QuartzConfig = {
  configuration: {
    pageTitle: "Forged & Sent · Docs",
    enableSPA: false,
    enablePopovers: false,
    analytics: null,
    locale: "en-US",
    baseUrl: "forged-sent.github.io/ForgedAndSentFitness",
    ignorePatterns: ["knowledge/archive/**", "knowledge/handoffs/TEMPLATE.md", "**/.obsidian/**"],
    defaultDateType: "modified",
    theme: {
      fontOrigin: "googleFonts",
      cdnCaching: false,
      typography: { header: "Saira Condensed", body: "IBM Plex Sans", code: "IBM Plex Mono" },
      colors: {
        lightMode: {
          light: "#f3f0eb", lightgray: "#d1c9c0", gray: "#68615b", darkgray: "#292521",
          dark: "#292521", secondary: "#ae4514", tertiary: "#9d3e13",
          highlight: "#e4dfd8", textHighlight: "#f4aa7680",
        },
        darkMode: {
          light: "#151719", lightgray: "#414448", gray: "#b6b3ae", darkgray: "#f2f0eb",
          dark: "#f2f0eb", secondary: "#f17b32", tertiary: "#ff9a55",
          highlight: "#303337", textHighlight: "#f17b3280",
        },
      },
    },
  },
  plugins: {
    transformers: [
      Plugin.FrontMatter(),
      DocumentTitles(),
      ProposedSafety(),
      Plugin.SyntaxHighlighting({ keepBackground: false }),
      Plugin.ObsidianFlavoredMarkdown({ enableInHtmlEmbed: false, enableCheckbox: false }),
      Plugin.GitHubFlavoredMarkdown(),
      Plugin.TableOfContents(),
      Plugin.CrawlLinks({ markdownLinkResolution: "relative", prettyLinks: false }),
      Plugin.Description(),
      SanitizeProposed(),
    ],
    filters: [],
    emitters: [
      Plugin.ComponentResources(), Plugin.ContentPage(), Plugin.FolderPage(), Plugin.TagPage(),
      Plugin.ContentIndex({ enableSiteMap: false, enableRSS: false }),
      Plugin.Assets(), Plugin.Static(), Plugin.NotFoundPage(),
    ],
  },
}
export default config
