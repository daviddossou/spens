import { Controller } from "@hotwired/stimulus"

// The WhatsApp group invitation inside the bottom sheet: the QR view, the copy button, the
// "join" answer sent alongside the link, and what the server can't see on its own (QR viewed,
// link copied, sheet closed without an answer), reported to it.
export default class extends Controller {
  static targets = ["copyButton", "copyLabel"]
  static values = { source: String, answerUrl: String, eventsUrl: String, copiedLabel: String }

  showQr() {
    this.element.dataset.view = "qr"
    this.report("qr_viewed")
  }

  hideQr() {
    delete this.element.dataset.view
  }

  async copy() {
    const label = this.copyLabelTarget
    const original = label.textContent
    await navigator.clipboard.writeText(this.copyButtonTarget.dataset.url)

    label.textContent = this.copiedLabelValue
    this.report("link_copied")
    setTimeout(() => { label.textContent = original }, 2000)
  }

  // The link itself opens WhatsApp in a new tab; the answer is recorded on the side.
  join() {
    this.answered()
    this.send("PATCH", this.answerUrlValue, { answer: "join" })
    this.closeSheet()
  }

  answered() {
    this.isAnswered = true
  }

  closed() {
    if (this.isAnswered) return

    this.isAnswered = true
    this.report("dismissed")
  }

  closeSheet() {
    const sheet = this.element.closest('[data-controller~="bottom-sheet"]')
    if (sheet) this.application.getControllerForElementAndIdentifier(sheet, "bottom-sheet")?.close()
  }

  report(name) {
    this.send("POST", this.eventsUrlValue, { name, source: this.sourceValue })
  }

  // keepalive: the sheet may be closing, or WhatsApp opening, while this leaves
  send(method, url, params) {
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    fetch(url, {
      method,
      keepalive: true,
      headers: { "X-CSRF-Token": token, "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams(params).toString()
    })
  }
}
