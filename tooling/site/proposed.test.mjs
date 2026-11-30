import test from "node:test"
import assert from "node:assert/strict"
import { ProposedSafety, SanitizeProposed } from "./Proposed.tsx"

test("proposed HTML loses executable nodes, attributes, URLs and clobbering IDs", () => {
  const element = (tagName, properties = {}, children = []) => ({ type: "element", tagName, properties, children })
  const tree = { type: "root", children: [
    element("script", {}, [{ type: "text", value: "ATTACK" }]),
    element("iframe", { srcdoc: "ATTACK" }),
    element("style", {}, [{ type: "text", value: "ATTACK" }]),
    element("a", { href: "javascript:ATTACK", onClick: "ATTACK" }),
    element("img", { src: "data:image/svg+xml,ATTACK", onError: "ATTACK" }),
    element("h2", { id: "location" }, [{ type: "text", value: "Heading" }]),
    element("a", { href: "#location" }),
    element("span", { action: "javascript:ATTACK", method: "post", encType: "text/plain" }),
  ] }
  const file = { data: { slug: "proposed/pr-100/new", toc: [{ slug: "location" }] } }
  const result = SanitizeProposed().htmlPlugins({})[0]()(tree, file)
  const json = JSON.stringify(result)
  assert.ok(!json.includes('"tagName":"script"'))
  assert.ok(!json.includes('"tagName":"iframe"'))
  assert.ok(!json.includes('"tagName":"style"'))
  for (const unsafe of ["javascript:", "data:image", "onClick", "onError", "srcdoc"])
    assert.ok(!json.includes(unsafe), unsafe)
  for (const property of ["action", "method", "encType"])
    assert.ok(!json.includes(`"${property}":`), property)
  assert.ok(json.includes('"id":"user-content-location"'))
  assert.ok(json.includes('"href":"#user-content-location"'))
  assert.equal(file.data.toc[0].slug, "user-content-location")
})

test("proposed Mermaid never reaches the browser renderer", () => {
  const tree = { type: "root", children: [{ type: "code", lang: "mermaid", value: "flowchart LR" }] }
  ProposedSafety().markdownPlugins({})[0]()(tree, { data: { slug: "proposed/pr-100/new" } })
  assert.equal(tree.children[0].lang, "text")
})
