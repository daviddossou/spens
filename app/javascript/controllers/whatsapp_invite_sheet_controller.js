import { Controller } from "@hotwired/stimulus"

// The WhatsApp group invitation inside the bottom sheet: the QR view, the copy button, the
// "join" answer sent alongside the link, and what the server can't see (QR viewed, link
// copied, sheet closed without an answer).
export default class extends Controller {
  static targets = ["copyButton", "copyLabel"]
  static values = { source: String, count: Number, answerUrl: String, copiedLabel: String }

  showQr() {
    this.element.dataset.view = "qr"
    this.capture("whatsapp_invite_qr_viewed", { source: this.sourceValue })
  }

  hideQr() {
    delete this.element.dataset.view
  }

  async copy() {
    const label = this.copyLabelTarget
    const original = label.textContent
    await navigator.clipboard.writeText(this.copyButtonTarget.dataset.url)

    label.textContent = this.copiedLabelValue
    this.capture("whatsapp_invite_link_copied", { source: this.sourceValue })
    setTimeout(() => { label.textContent = original }, 2000)
  }

  // The link itself opens WhatsApp in a new tab; the answer is recorded on the side.
  join() {
    this.answered()
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    fetch(this.answerUrlValue, {
      method: "PATCH",
      keepalive: true,
      headers: { "X-CSRF-Token": token, "Content-Type": "application/x-www-form-urlencoded" },
      body: "answer=join"
    })
    this.closeSheet()
  }

  answered() {
    this.isAnswered = true
  }

  closed() {
    if (this.isAnswered) return

    this.isAnswered = true
    this.capture("whatsapp_invite_dismissed", { source: this.sourceValue, count: this.countValue })
  }

  closeSheet() {
    const sheet = this.element.closest('[data-controller~="bottom-sheet"]')
    if (sheet) this.application.getControllerForElementAndIdentifier(sheet, "bottom-sheet")?.close()
  }

  capture(event, properties) {
    window.posthog?.capture(event, properties)
  }
}
