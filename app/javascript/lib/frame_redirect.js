// A form saved inside a frame redirects to a page without that frame (the transaction form's
// "transaction_form" frame → the movement page). Turbo would print "Content missing": follow
// the redirect as a page instead. The bottom sheet and phrase-fill handle it first when open.
document.addEventListener("turbo:frame-missing", (event) => {
  const { response, visit } = event.detail
  if (event.defaultPrevented || !response?.redirected) return

  event.preventDefault()
  visit(response, { action: "replace" })
})
