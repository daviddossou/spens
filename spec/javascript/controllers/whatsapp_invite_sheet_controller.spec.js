import { describe, expect, it, vi } from "vitest"
import WhatsappInviteSheetController from "../../../app/javascript/controllers/whatsapp_invite_sheet_controller"
import { startStimulus } from "../helpers/stimulus"

const markup = `
  <div class="whatsapp-invite" data-controller="whatsapp-invite-sheet"
       data-whatsapp-invite-sheet-source-value="auto"
       data-whatsapp-invite-sheet-answer-url-value="/whatsapp_invite"
       data-whatsapp-invite-sheet-events-url-value="/whatsapp_invite_events"
       data-whatsapp-invite-sheet-copied-label-value="Copié"
       data-action="bottom-sheet:closed@window->whatsapp-invite-sheet#closed">
    <a id="join" href="#" data-action="whatsapp-invite-sheet#join">Rejoindre</a>
    <button id="qr" data-action="whatsapp-invite-sheet#showQr">QR</button>
    <button id="back" data-action="whatsapp-invite-sheet#hideQr">Retour</button>
    <button id="copy" data-url="https://chat.whatsapp.com/spens" data-whatsapp-invite-sheet-target="copyButton"
            data-action="whatsapp-invite-sheet#copy"><span data-whatsapp-invite-sheet-target="copyLabel">Copier</span></button>
  </div>
`

const stubFetch = () => {
  const fetch = vi.fn().mockResolvedValue({})
  vi.stubGlobal("fetch", fetch)
  return fetch
}

const reported = (name) =>
  expect.objectContaining({ method: "POST", keepalive: true, body: `name=${name}&source=auto` })

const closeSheet = () => window.dispatchEvent(new CustomEvent("bottom-sheet:closed"))

describe("WhatsappInviteSheetController", () => {
  it("swaps to the QR and back, reporting the QR view", async () => {
    const fetch = stubFetch()
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)
    const sheet = document.querySelector(".whatsapp-invite")

    document.getElementById("qr").click()
    expect(sheet.dataset.view).toBe("qr")
    expect(fetch).toHaveBeenCalledWith("/whatsapp_invite_events", reported("qr_viewed"))

    document.getElementById("back").click()
    expect(sheet.dataset.view).toBeUndefined()
  })

  it("copies the link, says so and reports it", async () => {
    const fetch = stubFetch()
    const writeText = vi.fn().mockResolvedValue()
    vi.stubGlobal("navigator", { clipboard: { writeText } })
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)

    document.getElementById("copy").click()
    await vi.waitFor(() => expect(document.getElementById("copy")).toHaveTextContent("Copié"))
    expect(writeText).toHaveBeenCalledWith("https://chat.whatsapp.com/spens")
    expect(fetch).toHaveBeenCalledWith("/whatsapp_invite_events", reported("link_copied"))
  })

  it("reports a close without an answer as dismissed", async () => {
    const fetch = stubFetch()
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)

    closeSheet()
    expect(fetch).toHaveBeenCalledWith("/whatsapp_invite_events", reported("dismissed"))
  })

  it("records a join on the side and never reports it as dismissed", async () => {
    const fetch = stubFetch()
    await startStimulus("whatsapp-invite-sheet", WhatsappInviteSheetController, markup)

    document.getElementById("join").click()
    closeSheet()

    expect(fetch).toHaveBeenCalledWith("/whatsapp_invite", expect.objectContaining({ method: "PATCH", body: "answer=join" }))
    expect(fetch).not.toHaveBeenCalledWith("/whatsapp_invite_events", reported("dismissed"))
  })
})
