import { describe, expect, it } from "vitest"
import { sessionNudge } from "lib/session_nudge"

const due = () => {
  const meta = document.createElement("meta")
  meta.name = "spens-whatsapp-invite-due"
  document.head.appendChild(meta)
  return meta
}

describe("sessionNudge", () => {
  it("gives the session to the invitation when it opens with the invitation due, for the whole session", () => {
    const meta = due()
    expect(sessionNudge()).toBe("invite")

    meta.remove()
    expect(sessionNudge()).toBe("invite")
  })

  it("leaves the session to the install banner when nothing is due", () => {
    expect(sessionNudge()).toBe("install")

    const meta = due()
    expect(sessionNudge()).toBe("install")
    meta.remove()
  })
})
