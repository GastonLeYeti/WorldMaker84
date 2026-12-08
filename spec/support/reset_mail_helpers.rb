# Helpers shared by the password-reset acceptance specs.
module ResetMailHelpers
  # Requests a reset e-mail for +email+ and returns the raw token of its link.
  def request_reset_token(email)
    ActionMailer::Base.deliveries.clear
    post "/users/password", params: { user: { email: email } }
    reset_token_in(ActionMailer::Base.deliveries.last.text_part.body.to_s)
  end

  # Raw reset token found in +content+ (one part of the e-mail).
  def reset_token_in(content)
    content[/reset_password_token=([^"&\s<]+)/, 1]
  end

  # The e-mail is multipart (text + HTML): returns both parts' content so
  # that a criterion can be checked against each of them.
  def mail_parts_content(mail)
    [ mail.text_part.body.to_s, mail.html_part.body.to_s ]
  end

  # Submits the new-password form for +token+.
  def reset_password_with(token, password)
    put "/users/password", params: {
      user: { reset_password_token: token, password: password, password_confirmation: password }
    }
  end

  # Response body without per-request noise (CSRF token, CSP nonce) and
  # without the submitted e-mail addresses echoed in a form field.
  def normalized_body(*emails)
    text = response.body.gsub(/(authenticity_token" value=")[^"]+/, '\1TOKEN')
                   .gsub(/nonce="[^"]+"/, 'nonce="NONCE"')
                   .gsub(/(name="csp-nonce" content=")[^"]+/, '\1NONCE')
    emails.reduce(text) { |memo, email| memo.gsub(email, "EMAIL") }
  end

  # Everything an observer could compare between two responses.
  def observable_response(*emails)
    { status: response.status, location: response.location, body: normalized_body(*emails) }
  end

  # Same snapshot, after following the redirect when there is one.
  def observable_response_after_redirect(*emails)
    snapshot = observable_response(*emails)
    return snapshot unless response.redirect?

    follow_redirect!
    snapshot.merge(final: observable_response(*emails))
  end
end
