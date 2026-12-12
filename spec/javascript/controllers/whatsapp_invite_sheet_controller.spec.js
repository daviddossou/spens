import { describe, expect, it, vi } from "vitest"
import WhatsappInviteSheetController from "../../../app/javascript/controllers/whatsapp_invite_sheet_controller"
import { startStimulus } from "../helpers/stimulus"

const markup = `
  <div class="whatsapp-invite" data-controller="whatsapp-invite-sheet"
       data-whatsapp-invite-sheet-source-value="auto" data-whatsapp-invite-sheet-count-value="2"
       data-whatsapp-invite-sheet-answer-url-value="/whatsapp_invite"
       data-whatsapp-invite-sheet-copied-label-value="Copié"
       data-action="bottom-sheet:closed@window->whatsapp-invite-sheet#closed">
    <a id="join" href="#" data-action="whatsapp-invite-sheet#join">Rejoindre</a>
    <button id="qr" data-action="whatsapp-invite-sheet#showQr">QR</button>
    <button id="back" data-action="whatsapp-invite-sheet#hideQr">Retour</button>
    <button id="copy" data-url="https://chat.whatsapp.com/spens" data-whatsapp-invite-sheet-target="copyButton"
            data-action="whatsapp-invite-sheet#copy"><span data-whatsapp-invite-sheet-target="copyLabel">Copier</span></button>
  </div>
`

const closeSheet = () => window.dispatchEvent(new CustomEvent("bottom-sheet:closed"))

describe("WhatsappInviteSheetController", () => {
  it("swaps to the QR and back, counting the QR view", async () => {
    window.posthog = { capture: vi.fn() }
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)
    const sheet = document.querySelector(".whatsapp-invite")

    document.getElementById("qr").click()
    expect(sheet.dataset.view).toBe("qr")
    expect(window.posthog.capture).toHaveBeenCalledWith("whatsapp_invite_qr_viewed", { source: "auto" })

    document.getElementById("back").click()
    expect(sheet.dataset.view).toBeUndefined()
  })

  it("copies the link and says so", async () => {
    window.posthog = { capture: vi.fn() }
    const writeText = vi.fn().mockResolvedValue()
    vi.stubGlobal("navigator", { clipboard: { writeText } })
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)

    document.getElementById("copy").click()
    await vi.waitFor(() => expect(document.getElementById("copy")).toHaveTextContent("Copié"))
    expect(writeText).toHaveBeenCalledWith("https://chat.whatsapp.com/spens")
    expect(window.posthog.capture).toHaveBeenCalledWith("whatsapp_invite_link_copied", { source: "auto" })
  })

  it("counts a close without an answer as dismissed", async () => {
    window.posthog = { capture: vi.fn() }
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)

    closeSheet()
    expect(window.posthog.capture).toHaveBeenCalledWith("whatsapp_invite_dismissed", { source: "auto", count: 2 })
  })

  it("records a join on the side and never counts it as dismissed", async () => {
    window.posthog = { capture: vi.fn() }
    const fetch = vi.fn().mockResolvedValue({})
    vi.stubGlobal("fetch", fetch)
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)

    document.getElementById("join").click()
    closeSheet()

    expect(fetch).toHaveBeenCalledWith("/whatsapp_invite", expect.objectContaining({ method: "PATCH", body: "answer=join" }))
    expect(window.posthog.capture).not.toHaveBeenCalledWith("whatsapp_invite_dismissed", expect.anything())
  })
})
