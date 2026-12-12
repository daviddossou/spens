import { beforeEach, describe, expect, it, vi } from "vitest"
import TurnstileController from "../../../app/javascript/controllers/turnstile_controller"
import { flushStimulus, startStimulus } from "../helpers/stimulus"

const markup = `
  <form>
    <div data-controller="turnstile" data-turnstile-sitekey-value="site-key"
         data-turnstile-pending-value="Checking you're not a robot…"
         data-turnstile-unavailable-value="The anti-bot check could not run.">
      <div data-turnstile-target="widget"></div>
      <p data-turnstile-target="status" hidden></p>
    </div>
    <button type="submit">Continue</button>
  </form>
`

let token
let widget

function submit() {
  const event = new Event("submit", { bubbles: true, cancelable: true })
  document.querySelector("form").dispatchEvent(event)
  return event
}

describe("TurnstileController", () => {
  beforeEach(() => {
    token = ""
    window.turnstile = {
      render: vi.fn((_element, options) => { widget = options; return "widget-1" }),
      getResponse: vi.fn(() => token),
      reset: vi.fn(),
      remove: vi.fn()
    }
    window.posthog = { capture: vi.fn() }
  })

  it("lets the form go when the token is already there", async () => {
    await startStimulus("turnstile", TurnstileController, markup)
    token = "token"

    expect(submit().defaultPrevented).toBe(false)
  })

  it("holds a submit sent before the token and sends it once the token arrives", async () => {
    await startStimulus("turnstile", TurnstileController, markup)
    const form = document.querySelector("form")
    form.requestSubmit = vi.fn()

    expect(submit().defaultPrevented).toBe(true)
    expect(document.querySelector("p")).toHaveTextContent("Checking you're not a robot…")
    expect(document.querySelector("p")).toBeVisible()
    expect(window.posthog.capture).toHaveBeenCalledWith("turnstile_submit_held", { widget: "checking" })

    token = "token"
    widget.callback("token")

    expect(form.requestSubmit).toHaveBeenCalledTimes(1)
    expect(document.querySelector("p")).not.toBeVisible()
    expect(window.posthog.capture).toHaveBeenCalledWith("turnstile_submit_released", { waited: "under_2s" })
  })

  it("sends nothing when the token arrives without a held submit", async () => {
    await startStimulus("turnstile", TurnstileController, markup)
    const form = document.querySelector("form")
    form.requestSubmit = vi.fn()

    widget.callback("token")

    expect(form.requestSubmit).not.toHaveBeenCalled()
  })

  it("says the check could not run, tracks the error code and retries on the next submit", async () => {
    await startStimulus("turnstile", TurnstileController, markup)
    submit()

    widget["error-callback"]("110200")

    expect(document.querySelector("p")).toHaveTextContent("The anti-bot check could not run.")
    expect(window.posthog.capture).toHaveBeenCalledWith("turnstile_widget_error", { code: "110200" })

    submit()
    expect(window.turnstile.reset).toHaveBeenCalledWith("widget-1")
  })

  it("says the check could not run when the Turnstile script fails to load", async () => {
    delete window.turnstile
    await startStimulus("turnstile", TurnstileController, markup)
    document.head.querySelector("script[src*='turnstile']").dispatchEvent(new Event("error"))
    await flushStimulus()

    expect(submit().defaultPrevented).toBe(true)
    expect(document.querySelector("p")).toHaveTextContent("The anti-bot check could not run.")
    expect(window.posthog.capture).toHaveBeenCalledWith("turnstile_widget_error", { code: "script_load_failed" })
  })
})
