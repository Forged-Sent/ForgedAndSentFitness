import { PageLayout, SharedLayout } from "./quartz/cfg"
import * as Component from "./quartz/components"
import Navigation from "./site/Navigation"
import ProposedBanner from "./site/Proposed"
import Decide from "./site/Decide"
import { Root } from "hast"

export const sharedPageComponents: SharedLayout = {
  head: Component.Head(), header: [], afterBody: [Decide()],
  footer: Component.Footer({ links: { "Source on GitHub": "https://github.com/Forged-Sent/ForgedAndSentFitness" } }),
}
const left = [Component.PageTitle(), Component.Search(), Component.Darkmode(), Navigation()]
export const defaultContentPageLayout: PageLayout = {
  beforeBody: [ProposedBanner()], left,
  right: [Component.DesktopOnly(Component.TableOfContents())],
}
export const defaultListPageLayout: PageLayout = {
  beforeBody: [ProposedBanner(), Component.ConditionalRender({
    component: Component.ArticleTitle(), condition: (page) => (page.tree as Root).children.length === 0,
  })], left, right: [],
}
