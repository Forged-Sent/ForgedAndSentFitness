import { QuartzComponent, QuartzComponentConstructor } from "../quartz/components/types"
// @ts-ignore: Quartz loads *.inline.js as the text of a browser script.
import script from "./decide.inline.js"

// The Decide page is sanitized like a proposed page, so it arrives without classes or
// controls. This component draws nothing itself: it carries the page's styles and the
// script that adds the answer controls in the browser. Both do nothing on other pages.
export default (() => {
  const Decide: QuartzComponent = () => <></>
  const page = `body[data-slug^="decide"] article`
  Decide.css = `
${page} section{border:1px solid var(--lightgray);border-radius:10px;padding:.25rem 1rem 1rem;margin:1.5rem 0;background:var(--light)}
${page} section h3{margin-top:.6rem;font-size:1.3rem;line-height:1.25}
${page} .decide-badge{margin:.9rem 0 0;font-size:.9rem;font-weight:600;color:var(--darkgray)}
${page} .decide-badge strong{display:inline-block;border:1px solid var(--secondary);color:var(--secondary);border-radius:999px;padding:.05rem .65rem;margin-right:.2rem}
${page} .decide-badge-now strong{background:var(--secondary);color:var(--light)}
${page} #user-content-decide-start li{margin:.35rem 0}
${page} details{margin-top:1rem;border-top:1px solid var(--lightgray);padding-top:.75rem}
${page} summary{cursor:pointer;font-weight:600;padding:.35rem 0}
${page} .decide-static,${page} .decide-hidden{display:none}
${page} .decide-form{margin:1rem 0;padding:1rem;border-radius:8px;background:var(--highlight)}
${page} .decide-choices{border:0;margin:0 0 1rem;padding:0;min-width:0}
${page} .decide-choices legend{font-weight:600;padding:0;margin-bottom:.5rem}
${page} .decide-choice{display:grid;grid-template-columns:auto 1fr;column-gap:.75rem;row-gap:.35rem;align-items:start;padding:.7rem .5rem;border-radius:6px;cursor:pointer}
${page} .decide-choice:focus-within{outline:2px solid var(--secondary);outline-offset:1px}
${page} .decide-form input{appearance:auto;transform:none;flex:none;width:1.35rem;height:1.35rem;margin:.1rem 0 0;accent-color:var(--secondary)}
${page} .decide-choice span{min-width:0}
${page} .decide-pick{grid-column:2;justify-self:start;font-size:.8rem;font-style:normal;font-weight:600;color:var(--tertiary);border:1px solid var(--tertiary);border-radius:999px;padding:.05rem .6rem}
${page} .decide-note-label{display:block;font-weight:600;margin-bottom:.35rem}
${page} .decide-note{display:block;width:100%;box-sizing:border-box;font:inherit;font-size:1rem;padding:.6rem;border:1px solid var(--gray);border-radius:6px;background:var(--light);color:var(--dark)}
${page} .decide-left,${page} .decide-hint,${page} .decide-shown{font-size:.85rem;color:var(--gray);margin:.3rem 0}
${page} .decide-status{font-weight:600;color:var(--tertiary);margin:.6rem 0 0;min-height:1.2em}
${page} .decide-post{display:block;box-sizing:border-box;width:100%;margin-top:.9rem;padding:.9rem 1rem;border-radius:8px;background:var(--secondary);color:var(--light);font-weight:700;font-size:1.05rem;text-align:center;text-decoration:none;cursor:pointer}
${page} .decide-post[aria-disabled="true"]{background:var(--lightgray);color:var(--darkgray);cursor:not-allowed}
${page} .decide-post:focus-visible,${page} .decide-copy:focus-visible,${page} .decide-note:focus-visible{outline:3px solid var(--dark);outline-offset:2px}
${page} .decide-filter{display:flex;gap:.6rem;align-items:center;padding:.6rem 0;font-weight:600;cursor:pointer}
${page} .decide-filter input{appearance:auto;transform:none;margin:0;width:1.35rem;height:1.35rem;flex:none;accent-color:var(--secondary)}
${page} .decide-copy{font:inherit;font-weight:600;padding:.5rem .8rem;border-radius:6px;border:1px solid var(--secondary);background:var(--light);color:var(--secondary);cursor:pointer}
${page} .decide-jump{display:flex;flex-wrap:wrap;gap:.5rem;align-items:center;margin:.6rem 0;padding:.75rem 1rem;border-radius:8px;background:var(--highlight)}
${page} .decide-jump-label{font-weight:600;flex-basis:100%}
${page} .decide-jump-box{font:inherit;font-size:1rem;padding:.5rem .6rem;border:1px solid var(--gray);border-radius:6px;background:var(--light);color:var(--dark);min-width:10rem}
${page} .decide-jump .decide-hint,${page} .decide-jump .decide-status{flex-basis:100%}
${page} .decide-mine,${page} .decide-back{font-weight:600;color:var(--secondary);margin:.6rem 0 0}
${page} .decide-next{display:inline-block;margin-top:.6rem;font-weight:700}
${page} .decide-done{border-left:4px solid var(--secondary);padding-left:.75rem}
@media(min-width:800px){${page} .decide-post{width:auto;display:inline-block;min-width:16rem}}
`
  Decide.afterDOMLoaded = script
  return Decide
}) satisfies QuartzComponentConstructor
