import { PageLayout, SharedLayout } from "./quartz/cfg"
import * as Component from "./quartz/components"
import Navigation from "./site/Navigation"

export const sharedPageComponents: SharedLayout = {
  head: Component.Head(), header: [], afterBody: [],
  footer: Component.Footer({ links: { "Source on GitHub": "https://github.com/Forged-Sent/ForgedAndSentFitness" } }),
}
const left = [Component.PageTitle(), Component.Search(), Component.Darkmode(), Navigation()]
export const defaultContentPageLayout: PageLayout = {
  beforeBody: [Component.ArticleTitle()], left,
  right: [Component.DesktopOnly(Component.TableOfContents())],
}
export const defaultListPageLayout: PageLayout = {
  beforeBody: [Component.ArticleTitle()], left, right: [],
}
