import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import WhatsappInviteController, { DELAY_SECONDS } from "../../../app/javascript/controllers/whatsapp_invite_controller"
import { startStimulus } from "../helpers/stimulus"

const markup = `
  <div data-controller="whatsapp-invite" data-whatsapp-invite-url-value="/whatsapp_invite?source=auto"></div>
  <input id="search">
  <turbo-frame id="modal"></turbo-frame>
`

describe("WhatsappInviteController", () => {
  let meta

  beforeEach(() => {
    meta = document.createElement("meta")
    meta.name = "spens-whatsapp-invite-due"
    document.head.appendChild(meta)
  })

  afterEach(() => meta.remove())

  // Only the timer's clock is faked: Stimulus still needs real timeouts to connect.
  const start = async () => {
    vi.spyOn(document, "visibilityState", "get").mockReturnValue("visible")
    vi.useFakeTimers({ toFake: [ "setInterval", "clearInterval" ] })
    await startStimulus("whatsapp-invite", WhatsappInviteController, markup)
  }

  const frame = () => document.getElementById("modal")

  it("opens the invitation in the sheet after a minute on the dashboard, once per session", async () => {
    await start()

    await vi.advanceTimersByTimeAsync((DELAY_SECONDS - 1) * 1000)
    expect(frame()).not.toHaveAttribute("src")

    await vi.advanceTimersByTimeAsync(1000)
    expect(frame()).toHaveAttribute("src", "/whatsapp_invite?source=auto")
    expect(sessionStorage.getItem("spens-whatsapp-invite-opened")).toBe("1")
  })

  it("pauses while a sheet is open or a field is being typed in", async () => {
    await start()

    document.body.classList.add("bottom-sheet-open")
    await vi.advanceTimersByTimeAsync(DELAY_SECONDS * 1000)
    expect(frame()).not.toHaveAttribute("src")
    document.body.classList.remove("bottom-sheet-open")

    document.getElementById("search").focus()
    await vi.advanceTimersByTimeAsync(DELAY_SECONDS * 1000)
    expect(frame()).not.toHaveAttribute("src")
    document.getElementById("search").blur()

    await vi.advanceTimersByTimeAsync(DELAY_SECONDS * 1000)
    expect(frame()).toHaveAttribute("src")
  })

  it("stays quiet in a session that belongs to the install banner", async () => {
    sessionStorage.setItem("spens-session-nudge", "install")
    await start()

    await vi.advanceTimersByTimeAsync(DELAY_SECONDS * 2000)
    expect(frame()).not.toHaveAttribute("src")
  })
})
