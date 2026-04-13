class UiController < ActionController::API
  def status
    path = Rails.public_path.join("status.html")
    render html: path.read.html_safe, content_type: "text/html; charset=utf-8"
  end
end
