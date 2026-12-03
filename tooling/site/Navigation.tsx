import { QuartzComponent, QuartzComponentConstructor } from "../quartz/components/types"
import { pathToRoot } from "../quartz/util/path"

export default (() => {
  const Navigation: QuartzComponent = ({ fileData }) => {
    const root = pathToRoot(fileData.slug!)
    const items = [
      ["Decisions we need to make", "decide/"],
      ["Needs your attention", "knowledge/LIVE"],
      ["Decision register", "decisions/"],
      ["Architecture", "architecture/SYSTEM"],
      ["Plan", "knowledge/WORK-BOARD-VIEW"],
      ["Feature contracts", "features/README"],
      ["Proposed", "proposed/"],
      ["Architecture Atlas", "atlas/"],
      ["Home", ""],
    ]
    return <nav aria-label="Project navigation"><ul>{items.map(([label, href]) =>
      <li><a href={`${root}/${href}`}>{label}</a></li>)}</ul></nav>
  }
  Navigation.css = `nav[aria-label="Project navigation"] ul{list-style:none;padding:0}nav[aria-label="Project navigation"] li{margin:.65rem 0}article{overflow-wrap:anywhere}table{display:block;overflow-x:auto;max-width:100%}.sidebar.left{gap:1rem!important}@media(max-width:800px){.sidebar.left{flex-wrap:wrap!important;height:auto!important}.sidebar.left nav{width:100%}.sidebar.left nav ul{display:flex;flex-wrap:wrap;gap:.6rem 1rem}.sidebar.left nav li{margin:0}}`
  return Navigation
}) satisfies QuartzComponentConstructor
