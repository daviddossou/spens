// One nudge per browser session. A session that opens while the WhatsApp group invitation is
// due belongs to the invitation; the install banner waits for a session of its own.
const KEY = "spens-session-nudge"

export function sessionNudge(doc = document) {
  const fresh = doc.querySelector('meta[name="spens-whatsapp-invite-due"]') ? "invite" : "install"

  try {
    const decided = sessionStorage.getItem(KEY)
    if (decided) return decided

    sessionStorage.setItem(KEY, fresh)
  } catch {
    // sessionStorage unavailable (private mode): decide from this page alone
  }
  return fresh
}
