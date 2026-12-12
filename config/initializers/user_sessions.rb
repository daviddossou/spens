# Backs each signed-in cookie with a UserSession row (see the model for why).

Warden::Manager.after_set_user except: :fetch do |user, warden, opts|
  next unless user.is_a?(User)

  store = warden.session(opts[:scope])
  UserSession.where(id: store[UserSession::WARDEN_KEY]).delete_all if store[UserSession::WARDEN_KEY]
  store[UserSession::WARDEN_KEY] = UserSession.start(user).id
end

Warden::Manager.after_set_user only: :fetch do |user, warden, opts|
  next unless user.is_a?(User)

  store = warden.session(opts[:scope])
  session_id = store[UserSession::WARDEN_KEY]

  if session_id.nil?
    # Signed in before sessions were tracked: adopt the cookie instead of signing everyone out.
    store[UserSession::WARDEN_KEY] = UserSession.start(user).id
  elsif (user_session = UserSession.active.find_by(id: session_id, user: user))
    user_session.seen!
  else
    warden.logout
  end
end

Warden::Manager.before_logout do |_user, warden, opts|
  session_id = warden.raw_session.dig("warden.user.#{opts[:scope]}.session", UserSession::WARDEN_KEY)
  UserSession.where(id: session_id).delete_all if session_id
end
