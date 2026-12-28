# frozen_string_literal: true

# Kaui's own setting for sign-ups, and the first tenant: Kill Bill has made it by now, so the
# administrator lands in it instead of on a form that asks for its key and secret.
Kaui.disable_sign_up_link = true

secure = !ENV['RAILWAY_PUBLIC_DOMAIN'].to_s.empty? && ENV['KAUI_INSECURE_COOKIES'] != 'true'
KauiStandalone::Application.config.session_store :cookie_store,
                                                 key: '_kaui-standalone_session',
                                                 secure: secure, httponly: true, same_site: :lax

# The key upstream ships signs nothing here, but it is public, so it goes.
Devise.secret_key = KauiStandalone::Application.config.secret_key_base

KauiStandalone::Application.config.after_initialize do
  id = ENV['RAILWAY_TENANT_ID']
  key = ENV['RAILWAY_TENANT_KEY']
  begin
    tenant = Kaui::Tenant.find_by(kb_tenant_id: id) || Kaui::Tenant.new(kb_tenant_id: id)
    tenant.name ||= Kaui::Tenant.exists?(name: 'Default') ? key : 'Default'
    tenant.api_key = key
    tenant.api_secret = ENV['RAILWAY_TENANT_SECRET']
    tenant.save!
    admin = Kaui::AllowedUser.where(kb_username: 'admin').first_or_create!(description: 'administrator')
    tenant.kaui_allowed_users << admin unless tenant.kaui_allowed_users.include?(admin)
    # Otherwise the first sign-in adds this row, and a double click on the button adds it twice
    # and shows an error. The password isn't in it: Kill Bill checks that at every sign-in.
    Kaui::User.where(kb_username: 'admin').first_or_create!
  rescue StandardError => e
    warn "railway: Kaui could not store the first tenant (#{e.class}: #{e.message}); add it under Admin, Tenants"
  end
  # The list of assets is made by the first request, and other requests in that moment fail with
  # error 500. So it is made here, before anybody can ask, and the sign-in page is rendered once.
  begin
    Rails.application.precompiled_assets
    env = Rack::MockRequest.env_for('http://localhost/users/sign_in', 'HTTP_X_FORWARDED_PROTO' => 'https')
    status, _headers, body = Rails.application.call(env)
    body.close if body.respond_to?(:close)
    warn "railway: warming up the sign-in page gave HTTP #{status}" unless status == 200
  rescue StandardError => e
    warn "railway: could not warm up the sign-in page (#{e.class}: #{e.message})"
  end
end
