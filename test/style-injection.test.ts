import assert from 'node:assert/strict'
import { test } from 'node:test'
import { LEANSPEC_STYLE_ID, LEANSPEC_STYLES, ensureLeanspecStyles } from '../src/client/styles.ts'

/**
 * Minimal `<style>` stand-in: counts writes so a repeat call can be proven not
 * to replace (and therefore not to restyle) an element that is already current.
 */
function makeStyleElement(id = '', initialText = '') {
  let text = initialText
  let writes = 0
  return {
    id,
    tagName: 'STYLE',
    get textContent() { return text },
    set textContent(next: string) {
      text = next
      writes += 1
    },
    get writes() { return writes },
  }
}

type FakeStyle = ReturnType<typeof makeStyleElement>

function createFakeDocument(initial: FakeStyle[] = []) {
  const byId = new Map(initial.map(element => [element.id, element]))
  const appended: FakeStyle[] = []
  const doc = {
    getElementById(id: string): FakeStyle | null {
      return byId.get(id) ?? null
    },
    createElement(tag: string): FakeStyle {
      assert.equal(tag, 'style')
      return makeStyleElement()
    },
    head: {
      appendChild(element: FakeStyle): FakeStyle {
        appended.push(element)
        byId.set(element.id, element)
        return element
      },
    },
  }
  return {
    doc,
    appended,
    remove(element: FakeStyle): void {
      byId.delete(element.id)
      const index = appended.indexOf(element)
      if (index !== -1) appended.splice(index, 1)
    },
  }
}

function withDocument<T>(doc: unknown, run: () => T): T {
  const holder = globalThis as { document?: unknown }
  const previous = holder.document
  holder.document = doc
  try {
    return run()
  } finally {
    if (previous === undefined) delete holder.document
    else holder.document = previous
  }
}

test('a fresh page receives one stylesheet, and repeat calls leave it alone', () => {
  const fake = createFakeDocument()
  withDocument(fake.doc, () => {
    ensureLeanspecStyles()
    assert.equal(fake.appended.length, 1)
    const style = fake.appended[0]
    assert.ok(style)
    assert.equal(style.id, LEANSPEC_STYLE_ID)
    assert.equal(style.textContent, LEANSPEC_STYLES)
    assert.equal(style.writes, 1)

    ensureLeanspecStyles()
    assert.equal(fake.appended.length, 1, 'a second mount must not add a duplicate style node')
    assert.equal(style.writes, 1, 'an up-to-date stylesheet is not rewritten')
  })
})

test('a hot-reloaded build replaces the previous version stylesheet in place', () => {
  // The exact state left behind by updating 0.2.0 -> 0.2.2 without reloading
  // the app: 0.2.0 CSS is still in the document and has no resize-handle rule.
  const stale = makeStyleElement(LEANSPEC_STYLE_ID, '.dsh-leanspec-popover { width: 1040px; }')
  assert.equal(stale.textContent.includes('.dsh-leanspec-resize'), false)
  const fake = createFakeDocument([stale])

  withDocument(fake.doc, () => {
    ensureLeanspecStyles()

    assert.equal(fake.appended.length, 0, 'the existing style node is reused, not duplicated')
    assert.equal(fake.doc.getElementById(LEANSPEC_STYLE_ID), stale)
    assert.equal(stale.textContent, LEANSPEC_STYLES)
    assert.match(stale.textContent, /\.dsh-leanspec-resize \{/)
    assert.match(stale.textContent, /--panel-w/)

    const writes = stale.writes
    ensureLeanspecStyles()
    assert.equal(stale.writes, writes, 'a matching stylesheet is left untouched')
  })
})

test('a stylesheet removed from the document is inserted again', () => {
  const fake = createFakeDocument()
  withDocument(fake.doc, () => {
    ensureLeanspecStyles()
    assert.equal(fake.appended.length, 1)

    fake.remove(fake.appended[0]!)
    ensureLeanspecStyles()

    assert.equal(fake.appended.length, 1, 'the removed node is gone; only the new one remains')
    assert.equal(fake.doc.getElementById(LEANSPEC_STYLE_ID)?.textContent, LEANSPEC_STYLES)
  })
})
