import { beforeEach, describe, expect, it, vi } from "vitest"
import "lib/frame_redirect"

// What Turbo dispatches when a response lacks the frame a form was submitted in.
function frameMissing(target, { redirected }) {
  const visit = vi.fn()
  const event = new CustomEvent("turbo:frame-missing", {
    bubbles: true,
    cancelable: true,
    detail: { response: { redirected, url: "http://localhost/transactions/42" }, visit }
  })
  target.dispatchEvent(event)
  return { event, visit }
}

describe("frame redirect", () => {
  beforeEach(() => {
    document.body.innerHTML = `
      <turbo-frame id="modal">
        <turbo-frame id="transaction_form"><form></form></turbo-frame>
      </turbo-frame>`
  })

  it("follows a saved form's redirect as a page visit instead of showing Content missing", () => {
    const { event, visit } = frameMissing(document.getElementById("transaction_form"), { redirected: true })

    expect(event.defaultPrevented).toBe(true)
    expect(visit).toHaveBeenCalledWith(event.detail.response, { action: "replace" })
  })

  it("leaves a frame that is missing without a redirect to Turbo", () => {
    const { event, visit } = frameMissing(document.getElementById("transaction_form"), { redirected: false })

    expect(event.defaultPrevented).toBe(false)
    expect(visit).not.toHaveBeenCalled()
  })

  it("lets the bottom sheet handle it when it already did", () => {
    const frame = document.getElementById("transaction_form")
    frame.addEventListener("turbo:frame-missing", (event) => event.preventDefault())

    const { visit } = frameMissing(frame, { redirected: true })

    expect(visit).not.toHaveBeenCalled()
  })
})
