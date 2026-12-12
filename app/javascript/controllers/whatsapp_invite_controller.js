import { Controller } from "@hotwired/stimulus"
import { sessionNudge } from "lib/session_nudge"

const ELAPSED_KEY = "spens-whatsapp-invite-elapsed"
const OPENED_KEY = "spens-whatsapp-invite-opened"
export const DELAY_SECONDS = 60

// Opens the WhatsApp group invitation about a minute after the dashboard shows up. The minute
// only runs while the dashboard is on screen and idle: never over a sheet, the menu or a field
// being typed in. Leaving the dashboard pauses it; coming back resumes it.
export default class extends Controller {
  static values = { url: String }

  connect() {
    if (sessionNudge() !== "invite" || read(OPENED_KEY)) return

    this.elapsed = Number(read(ELAPSED_KEY)) || 0
    this.timer = setInterval(() => this.tick(), 1000)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  tick() {
    if (!this.idle()) return

    this.elapsed += 1
    write(ELAPSED_KEY, this.elapsed)
    if (this.elapsed >= DELAY_SECONDS) this.open()
  }

  idle() {
    if (document.visibilityState !== "visible") return false
    if (document.body.classList.contains("bottom-sheet-open")) return false
    if (document.querySelector(".app-header__dropdown[data-visible]")) return false

    const active = document.activeElement
    return !(active && active.matches("input, textarea, select, [contenteditable]"))
  }

  open() {
    clearInterval(this.timer)
    write(OPENED_KEY, "1")
    const frame = document.getElementById("modal")
    if (frame) frame.setAttribute("src", this.urlValue)
  }
}

function read(key) {
  try {
    return sessionStorage.getItem(key)
  } catch {
    return null
  }
}

function write(key, value) {
  try {
    sessionStorage.setItem(key, String(value))
  } catch {
    // sessionStorage unavailable (private mode): the minute restarts on each dashboard visit
  }
}
