# Gives the views link and navigation helpers.
# @rbs module-self: ActionView::Base
# @rbs module-self: _RbsRailsPathHelpers
module ApplicationHelper
  # @type const Appkit::QrCodeLink: untyped
  # @type const Appkit::Menu: untyped
  # @type const Appkit::Menu::Link: untyped
  # @type const Current: untyped

  # The request's menu: MenuMap defines it on the controller and exposes it with `helper_method`.
  # @rbs () -> untyped
  def request_menu
    # @type var view: untyped
    view = self
    view.menu
  end

  # Returns the path of a QR code that signs the user in on another device.
  # QrCodeController expects an already-signed payload, not a raw URL.
  # @rbs (User user) -> String
  def transfer_qr_code_path(user)
    # @type var user: untyped
    qr_code_path(Appkit::QrCodeLink.new(session_transfer_url(user.transfer_id)).signed)
  end

  # The title-bar back link of a record page: the menu's back link, else a link to the fallback
  # labelled with the current hub. Never nil, so a failed nested save still shows it.
  # @rbs (String fallback) -> untyped
  def record_back_link(fallback)
    menu = request_menu
    menu.back(fallback) || Appkit::Menu::Link.new(label: menu.current_hub.label, path: fallback)
  end

  # A hidden field that carries the menu origin through a form, so the back link survives a save.
  # Nothing without an origin, and nothing outside a signed-in request, such as a broadcast render.
  # @rbs () -> String?
  def origin_field
    return unless Current.user

    key = request_menu.origin_key
    hidden_field_tag(:from, key, id: nil) if key
  end
end
