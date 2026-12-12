import { Controller } from "@hotwired/stimulus"

// Renders a Turnstile widget explicitly so it survives Turbo navigations and form re-renders.
// The check is invisible and takes seconds on a slow phone: a submit sent before the token
// exists is held and goes through once it arrives, instead of failing on the server.
const API_URL = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit"
let apiLoading

function loadApi() {
  if (window.turnstile) return Promise.resolve()
  apiLoading ||= new Promise((resolve, reject) => {
    const script = document.createElement("script")
    script.src = API_URL
    script.async = true
    script.onload = resolve
    script.onerror = () => { apiLoading = null; script.remove(); reject(new Error("turnstile api failed to load")) }
    document.head.appendChild(script)
  })
  return apiLoading
}

function waitBucket(ms) {
  if (ms < 2000) return "under_2s"
  if (ms < 5000) return "2_to_5s"
  if (ms < 15000) return "5_to_15s"
  return "over_15s"
}

export default class extends Controller {
  static targets = ["widget", "status"]
  static values = { sitekey: String, pending: String, unavailable: String }

  connect() {
    this.form = this.element.closest("form")
    this.onSubmit = (event) => this.#holdUntilToken(event)
    this.form?.addEventListener("submit", this.onSubmit)
    this.#render()
  }

  disconnect() {
    this.form?.removeEventListener("submit", this.onSubmit)
    this.held = null
    if (this.widgetId === undefined) return
    window.turnstile.remove(this.widgetId)
    this.widgetId = undefined
  }

  async #render() {
    try {
      await loadApi()
    } catch {
      this.unavailable = true
      this.#track("turnstile_widget_error", { code: "script_load_failed" })
      if (this.held) this.#show(this.unavailableValue)
      return
    }
    if (!this.element.isConnected || this.widgetId !== undefined) return

    this.unavailable = false
    this.widgetTarget.replaceChildren() // drop a stale iframe restored from the Turbo cache
    this.widgetId = window.turnstile.render(this.widgetTarget, {
      sitekey: this.sitekeyValue,
      appearance: "interaction-only",
      language: document.documentElement.lang || "auto",
      callback: () => this.#release(),
      "expired-callback": () => window.turnstile.reset(this.widgetId),
      "error-callback": (code) => this.#failed(code)
    })
  }

  #holdUntilToken(event) {
    if (this.#token()) return

    event.preventDefault()
    if (!this.held) this.#track("turnstile_submit_held", { widget: this.#state() })
    this.held ||= { submitter: event.submitter, at: Date.now() }

    if (this.unavailable) {
      this.#show(this.unavailableValue)
      this.#render()
    } else if (this.errored) {
      this.errored = false
      this.#show(this.pendingValue)
      window.turnstile.reset(this.widgetId)
    } else {
      this.#show(this.pendingValue)
    }
  }

  #release() {
    this.errored = false
    if (!this.held) return

    const { submitter, at } = this.held
    this.held = null
    this.#show(null)
    this.#track("turnstile_submit_released", { waited: waitBucket(Date.now() - at) })
    this.form.requestSubmit(submitter || undefined)
  }

  #failed(code) {
    this.errored = true
    this.#track("turnstile_widget_error", { code: String(code) })
    if (this.held) this.#show(this.unavailableValue)
  }

  #state() {
    if (this.unavailable) return "script_failed"
    return this.errored ? "error" : "checking"
  }

  #token() {
    return this.widgetId !== undefined && window.turnstile.getResponse(this.widgetId)
  }

  #show(text) {
    this.statusTarget.textContent = text || ""
    this.statusTarget.hidden = !text
  }

  #track(event, properties) {
    window.posthog?.capture?.(event, properties)
  }
}
