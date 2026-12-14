Rails.application.routes.draw do
  # Register Devise user mapping for Warden session management (no routes generated)
  devise_for :users, skip: :all

  get "sitemap.xml", to: "sitemaps#show", defaults: { format: :xml }

  # Locale support - wrap routes in scope for i18n
  scope "(:locale)", locale: /en|fr/ do
    # Passwordless auth routes (within devise_scope for Warden integration)
    devise_scope :user do
      get "sign_in", to: "auth/sessions#new", as: :new_user_session
      post "sign_in", to: "auth/sessions#create", as: :user_session
      delete "sign_out", to: "auth/sessions#destroy", as: :destroy_user_session

      get "sign_up", to: "auth/registrations#new", as: :new_user_registration
      post "sign_up", to: "auth/registrations#create", as: :user_registration

      get "verify", to: "auth/verifications#show", as: :auth_verification
      post "verify", to: "auth/verifications#create"
      post "verify/resend", to: "auth/verifications#resend", as: :resend_otp
    end

    # Profile management
    get "profile/edit", to: "users/profile#edit", as: :edit_profile
    patch "profile", to: "users/profile#update", as: :profile
    put "profile", to: "users/profile#update"
    delete "profile", to: "users/profile#destroy"

    # Device time zone capture (JS posts the IANA zone when it changes)
    patch "time_zone", to: "users/time_zones#update", as: :time_zone

    # Daily reminder: the member's setting, the browser's push subscription, the e-mail's stop link
    resource :reminder, only: :update
    get "reminder/unsubscribe", to: "reminders#unsubscribe", as: :reminder_unsubscribe
    post "reminder/unsubscribe", to: "reminders#stop"
    resource :push_subscription, only: [ :create, :destroy ]

    # Invitation to the users' WhatsApp group, in the bottom sheet
    resource :whatsapp_invite, only: [ :show, :update ]
    resources :whatsapp_invite_events, only: :create

    # Lifecycle e-mails (welcome...): open pixel, tracked link, stop link
    get "e/:email/open", to: "email_events#open", as: :email_open
    get "e/:email/click", to: "email_events#click", as: :email_click
    get "emails/unsubscribe", to: "email_preferences#unsubscribe", as: :email_unsubscribe
    post "emails/unsubscribe", to: "email_preferences#stop"

    # Main application routes
    root "home#index"
    get "welcome", to: "landing#show", as: :landing
    get "guide", to: "landing#guide", as: :guide
    get "guide/thanks", to: "landing#guide_thanks", as: :guide_thanks
    # Install page for the PWA (until the store apps ship): one link to share
    get "download", to: "landing#download", as: :download
    # Sign-up page of the WhatsApp training cohort (French only, one URL)
    get "cohorte", to: "cohorts#show", as: :cohort
    get "install", to: redirect { |params, _| "/#{[ params[:locale], "download" ].compact.join("/")}" }
    post "meta/events", to: "meta_events#create", as: :meta_events
    # Short redirects printed in the guide PDF (QR codes + links)
    get "g/:code", to: "short_links#show", as: :short_link
    # The users' WhatsApp group, through Spens so every way in is counted
    get "whatsapp-group", to: "whatsapp_groups#show", as: :whatsapp_group
    # Short redirects posted in the WhatsApp training group (one code per message)
    get "c/:code", to: "cohort_links#show", as: :cohort_link
    get "privacy", to: "legal#privacy", as: :privacy
    get "terms", to: "legal#terms", as: :terms
    get "dashboard", to: "home#show"

    # Transactions
    resources :transactions, only: [ :new, :create, :show, :edit, :update, :destroy ] do
      # One-field editors for the detail page: each fact opens its own selector
      # in a bottom sheet and PATCHes transactions#update with just that field.
      get "facts/:fact", to: "transactions/facts#edit", on: :member, as: :fact,
                         constraints: { fact: /category|account|date/ }
    end

    # Statement import
    resources :statement_imports, only: [ :create, :show, :destroy ] do
      member do
        get :progress
        post :analyze
        post :save
        post :undo
      end
      post :dismiss_hint, on: :collection
      resources :captures, only: [ :create, :destroy ], module: :statement_imports
      resources :lines, only: [ :edit, :update ], module: :statement_imports do
        member do
          post :restore
          post :ignore
          post :keep
        end
      end
    end

    # Goals
    resources :goals, only: [ :index, :show, :new, :create, :edit, :update, :destroy ]

    # Debts
    resources :debts, only: [ :index, :show, :new, :create, :edit, :update ] do
      # Each lifecycle action is its own resource (SRP): create the write-off to
      # stop counting on a debt, destroy it to bring it back; create a
      # compensation to offset a two-way relation.
      resource :write_off, only: [ :create, :destroy ], module: :debts
      resource :compensation, only: :create, module: :debts
    end

    # Accounts
    resources :accounts, only: [ :index, :show, :new, :create, :edit, :update, :destroy ] do
      resource :archive, only: [ :create, :destroy ], module: :accounts
    end

    # Monthly budget (forecast + past-month summary), its recurring items and per-month entries
    resources :budgets, only: [ :index ] do
      # The finished-month view is now the Budget page in Bilan mode; the old
      # /summary URL redirects to the same month on index (see controller).
      collection do
        get :summary
        # What one category's month is made of: keyed on category + month, the
        # budget line (when there is one) only overlays the header.
        get "categories/:id", to: "budgets/categories#show", as: :category
      end
    end
    resources :budget_items, only: [ :new, :create, :edit, :update, :destroy ]
    resources :budget_entries, only: [ :edit, :update ] do
      member { post :revert }
    end

    # Spaces
    resources :spaces, only: [ :index, :new, :create, :edit, :update, :destroy ] do
      resource :selection, only: :create, module: :spaces
      resources :members, only: [ :index, :new, :create ], module: :spaces
      # The space's learned vocabulary (personal category/kind mappings)
      resources :mappings, only: [ :index, :update, :destroy ], module: :spaces
    end

    # Invitations (accept flow only — creating invitations goes through spaces/members)
    resources :invitations, only: []
    get "invitations/:token/accept", to: "invitations#show", as: :accept_invitation

    # Analytics
    get "analytics", to: "analytics#index", as: :analytics

    # Admin area (gated by Admin::BaseController; not space-scoped)
    namespace :admin do
      root "dashboard#show"

      resources :learned_aliases, only: [ :index, :create, :update ] do
        scope module: :learned_aliases do
          resource :approval, only: :create
          resource :rejection, only: [ :create, :destroy ]
        end
      end
      resources :learned_keywords, only: [ :index, :create, :update ] do
        scope module: :learned_keywords do
          resource :approval, only: :create
          resource :rejection, only: [ :create, :destroy ]
        end
      end
      resources :corrections, only: :index do
        scope module: :corrections do
          resource :lesson, only: :create
          resource :dismissal, only: :create
        end
      end
      resources :category_gaps, only: :index
      namespace :category_gaps do
        resources :mappings, only: :create
        resources :dismissals, only: :create
      end
      resources :taxonomy_nodes do
        scope module: :taxonomy_nodes do
          resource :activation, only: [ :create, :destroy ]
          resource :position, only: :update
        end
      end
      resource :taxonomy_order, only: :update

      # Read-only JSON snapshot of the tree (+ usage, aliases, coverage, gaps).
      resource :taxonomy_export, only: :show, defaults: { format: :json }

      resources :users, only: [ :index, :show ] do
        scope module: :users do
          resource :impersonation, only: :create
          resource :admin_role, only: [ :create, :destroy ]
          resource :internal_flag, only: [ :create, :destroy ]
        end
      end

      resources :quick_entry_attempts, only: :index
      resources :audit_logs, only: :index
      resource :system, only: :show, controller: :system
    end

    # Stop impersonating — OUTSIDE the admin gate, since current_user is the impersonated
    # (non-admin) user mid-impersonation. Guarded by the true-admin id stashed in the session.
    delete "stop_impersonating", to: "impersonations#destroy", as: :stop_impersonating

    # Onboarding routes
    get "onboarding", to: "onboarding#show"

    namespace :onboarding do
      resource :savings_projections, only: [ :show, :update ]
      resource :financial_goals, only: [ :show, :update ]
      resource :profile_setups, only: [ :show, :update ]
      resource :first_days, only: [ :show, :update ]
      resource :balances, only: [ :show, :update ]
      resource :summaries, only: [ :show, :update ]
      resource :qualification, only: :update
    end
  end

  # Solid Errors dashboard — admin-only, outside the locale scope (engine paths aren't localized).
  # Warden-level gate; mid-impersonation the current user is the (non-admin) target, so it stays shut.
  authenticate :user, ->(user) { user.admin? } do
    mount SolidErrors::Engine, at: "/admin/errors"
  end

  # Sidekiq web interface (only in development)
  if Rails.env.development?
    require "sidekiq/web"
    mount Sidekiq::Web => "/sidekiq"
    mount LetterOpenerWeb::Engine, at: "/letter_opener"
  end

  # Health check and PWA routes (outside locale scope)
  get "up" => "rails/health#show", as: :rails_health_check

  # Turbo Native path configuration — fetched by the Android/iOS app at boot
  get ".well-known/turbo/native-path-configuration",
      to: "path_configuration#show",
      defaults: { format: :json },
      as: :turbo_native_path_configuration
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end
