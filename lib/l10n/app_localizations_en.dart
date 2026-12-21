// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SEn extends S {
  SEn([String locale = 'en']) : super(locale);

  @override
  String get guest_romantic_request_sent =>
      'We\'ve notified the property. They\'ll contact you to confirm the details.';

  @override
  String get guest_romantic_request_error =>
      'We couldn\'t register your request. Please try again.';

  @override
  String get common_app_name => 'BF Stay';

  @override
  String get common_cancel => 'Cancel';

  @override
  String get common_exit => 'Exit';

  @override
  String get common_save => 'Save';

  @override
  String get common_delete => 'Delete';

  @override
  String get common_close => 'Close';

  @override
  String get common_loading => 'Loading...';

  @override
  String get common_retry => 'Retry';

  @override
  String get common_accept => 'Accept';

  @override
  String get common_continue => 'Continue';

  @override
  String get common_back => 'Back';

  @override
  String get common_ok => 'OK';

  @override
  String get common_error => 'Error';

  @override
  String get common_success => 'Success';

  @override
  String get common_no_data => 'No data';

  @override
  String get common_yes => 'Yes';

  @override
  String get common_no => 'No';

  @override
  String get common_send => 'Send';

  @override
  String get common_edit => 'Edit';

  @override
  String get common_search => 'Search';

  @override
  String get common_later => 'Later';

  @override
  String get common_update => 'Update';

  @override
  String get common_understood => 'Understood';

  @override
  String get common_exit_app_title => 'Exit BF Stay';

  @override
  String get common_exit_app_message =>
      'Are you sure you want to exit the app?\n\nYour session will remain active when you come back.';

  @override
  String get common_logout_title => 'Sign Out';

  @override
  String get common_logout_message =>
      'Are you sure you want to sign out?\n\nYou can log back in with your booking code whenever you need to.';

  @override
  String get common_logout_button => 'Sign Out';

  @override
  String get common_splash_ready => 'Ready';

  @override
  String get common_splash_loading => 'Loading...';

  @override
  String get common_update_force_title => 'Update Required';

  @override
  String get common_update_available_title => 'New Version Available';

  @override
  String get common_update_force_message =>
      'You need to update the app to continue using it. This version includes important improvements and security fixes.';

  @override
  String get common_update_available_message =>
      'A new version is available with improvements and fixes. Would you like to update now?';

  @override
  String common_update_version(String version) {
    return 'Version $version';
  }

  @override
  String get common_page_not_found => 'Page not found';

  @override
  String get common_invalid_route => 'Invalid route';

  @override
  String get common_back_to_home => 'Back to home';

  @override
  String get common_theme_light => 'Light';

  @override
  String get common_theme_dark => 'Dark';

  @override
  String get common_theme_mode_light => 'Light Mode';

  @override
  String get common_theme_mode_dark => 'Dark Mode';

  @override
  String get common_theme_system => 'System';

  @override
  String get common_theme_app_label => 'App theme';

  @override
  String common_copied_to_clipboard(String type) {
    return '$type copied to clipboard';
  }

  @override
  String get common_phone_type => 'Phone';

  @override
  String get common_email_type => 'Email';

  @override
  String get enum_booking_status_created => 'Created';

  @override
  String get enum_booking_status_confirmed => 'Confirmed';

  @override
  String get enum_booking_status_active => 'Active';

  @override
  String get enum_booking_status_in_house => 'In House';

  @override
  String get enum_booking_status_checked_out => 'Checked Out';

  @override
  String get enum_booking_status_closed => 'Closed';

  @override
  String get enum_booking_status_cancelled => 'Cancelled';

  @override
  String get enum_booking_status_created_desc =>
      'Booking created, pending confirmation';

  @override
  String get enum_booking_status_confirmed_desc =>
      'Booking confirmed, pending check-in';

  @override
  String get enum_booking_status_active_desc =>
      'Check-in validated, full panel accessible';

  @override
  String get enum_booking_status_in_house_desc =>
      'Guest physically at the property';

  @override
  String get enum_booking_status_checked_in_legacy_desc =>
      'Check-in validated (legacy)';

  @override
  String get enum_booking_status_checked_out_desc =>
      'Check-out completed, guest has left';

  @override
  String get enum_booking_status_closed_desc => 'Booking finished and closed';

  @override
  String get enum_booking_status_cancelled_desc => 'Booking cancelled';

  @override
  String get enum_checkin_status_not_started => 'Pending';

  @override
  String get enum_checkin_status_in_progress => 'In Progress';

  @override
  String get enum_checkin_status_submitted => 'Submitted';

  @override
  String get enum_checkin_status_validated => 'Validated';

  @override
  String get enum_checkin_status_rejected => 'Rejected';

  @override
  String get enum_checkin_status_cancelled => 'Cancelled';

  @override
  String get enum_checkin_status_not_started_desc =>
      'The guest has not started check-in yet';

  @override
  String get enum_checkin_status_in_progress_desc =>
      'The guest is filling in their details';

  @override
  String get enum_checkin_status_submitted_desc =>
      'Pending review by the administrator';

  @override
  String get enum_checkin_status_validated_desc =>
      'Check-in validated, stay authorized';

  @override
  String get enum_checkin_status_rejected_desc =>
      'Requires correction by the guest';

  @override
  String get enum_checkin_status_cancelled_desc =>
      'Booking cancelled, please contact reception';

  @override
  String get enum_checkout_status_not_started => 'Not Started';

  @override
  String get enum_checkout_status_requested => 'Requested';

  @override
  String get enum_checkout_status_validated => 'Validated';

  @override
  String get enum_checkout_status_rejected => 'Rejected';

  @override
  String get enum_checkout_status_not_started_desc =>
      'The stay is still in progress';

  @override
  String get enum_checkout_status_requested_desc =>
      'The guest has requested check-out';

  @override
  String get enum_checkout_status_validated_desc =>
      'Check-out validated, booking ready to close';

  @override
  String get enum_checkout_status_rejected_desc =>
      'There are issues to resolve';

  @override
  String get public_badge_exclusivity => 'GUARANTEED EXCLUSIVITY';

  @override
  String get public_hero_title_prefix => 'Your Stay, ';

  @override
  String get public_hero_title_suffix => 'Elevated';

  @override
  String get public_cta_access_booking => 'Access My Booking';

  @override
  String get public_services_section_title => 'Our Services';

  @override
  String get public_footer_brand_name => 'BF STAY';

  @override
  String public_footer_copyright(int year) {
    return '© $year BF Stay • All rights reserved';
  }

  @override
  String get public_footer_privacy_policy => 'Privacy Policy';

  @override
  String get public_service_checkin_title => 'Digital Check-in';

  @override
  String get public_service_checkin_desc => 'Check in without waiting.';

  @override
  String get public_service_checkout_title => 'Digital Check-out';

  @override
  String get public_service_checkout_desc => 'Quick and easy departure.';

  @override
  String get public_service_house_rules_title => 'House Rules';

  @override
  String get public_service_house_rules_desc => 'Rules and recommendations.';

  @override
  String get public_service_what_to_see_title => 'What to See';

  @override
  String get public_service_what_to_see_desc => 'Nearby points of interest.';

  @override
  String get public_service_parking_title => 'Parking';

  @override
  String get public_service_parking_desc => 'Parking options.';

  @override
  String get public_service_chat_title => 'Chat';

  @override
  String get public_service_chat_desc => '24/7 virtual concierge.';

  @override
  String get public_service_accommodations_title => 'Accommodations';

  @override
  String get public_service_accommodations_desc => 'Other properties.';

  @override
  String get public_service_reviews_title => 'Reviews';

  @override
  String get public_service_reviews_desc => 'Guest reviews.';

  @override
  String get public_service_parking_title_light => 'Nearby Parking';

  @override
  String get public_service_accommodations_title_light => 'Our Accommodations';

  @override
  String get public_service_accommodations_desc_light =>
      'Other available properties.';

  @override
  String get public_service_reviews_title_light => 'Reviews and Comments';

  @override
  String get public_hero_subtitle =>
      'Smart management for exclusive accommodations.';

  @override
  String get auth_login_brand_name => 'BF Stay';

  @override
  String get auth_login_subtitle => 'Control Panel';

  @override
  String get auth_feature_bookings => 'Booking management';

  @override
  String get auth_feature_checkin => 'Digital check-in';

  @override
  String get auth_feature_chat => 'Guest chat';

  @override
  String get auth_feature_keyless => 'Keyless access';

  @override
  String get auth_field_email => 'Email';

  @override
  String get auth_field_password => 'Password';

  @override
  String get auth_validation_email_required => 'Please enter your email';

  @override
  String get auth_validation_email_invalid => 'Please enter a valid email';

  @override
  String get auth_validation_password_required => 'Please enter your password';

  @override
  String get auth_validation_password_min_length =>
      'Password must be at least 6 characters';

  @override
  String get auth_forgot_password => 'Forgot your password?';

  @override
  String get auth_login_button => 'Sign In';

  @override
  String get auth_divider_or => 'or';

  @override
  String get auth_guest_access_button => 'Access with booking code';

  @override
  String get auth_login_footer => 'BF Stay © 2026';

  @override
  String get auth_recover_password_title => 'Recover Password';

  @override
  String get auth_recover_password_body =>
      'Enter your email and we will send you instructions to reset your password.';

  @override
  String get auth_recover_password_sent => 'Recovery email sent';

  @override
  String get auth_button_send => 'Send';

  @override
  String get auth_booking_access_title => 'Guest Access';

  @override
  String get auth_booking_benefit_code => 'Booking code';

  @override
  String get auth_booking_benefit_personal => 'Personalized access';

  @override
  String get auth_booking_benefit_instant => 'Instant access';

  @override
  String get auth_booking_benefit_secure_checkin => 'Secure check-in';

  @override
  String get auth_booking_code_info_short =>
      'You received your booking code in the confirmation email.';

  @override
  String get auth_booking_code_info_full =>
      'You received your booking code in your booking confirmation email.';

  @override
  String get auth_booking_desktop_subtitle =>
      'Enjoy your stay with digital access';

  @override
  String get auth_booking_form_subtitle =>
      'Enter your booking code to access your accommodation';

  @override
  String get auth_booking_field_code => 'Booking Code';

  @override
  String get auth_booking_code_hint => 'XX-XXXX-XXXX';

  @override
  String get auth_booking_validation_code_required =>
      'Please enter your booking code';

  @override
  String get auth_booking_validation_code_invalid =>
      'The code format is not valid';

  @override
  String get auth_booking_access_button => 'Access';

  @override
  String get auth_booking_help_title => 'Where do I find my code?';

  @override
  String get auth_booking_help_body =>
      'You received your booking code in the booking confirmation email. It has the format BF-XXXXX.';

  @override
  String get auth_booking_footer => 'BF Stay © 2026';

  @override
  String get auth_booking_error_title => 'Access Error';

  @override
  String get auth_booking_error_code_not_found =>
      'The booking code does not exist. Please check that you have entered it correctly.';

  @override
  String get auth_booking_error_code_expired =>
      'This booking code has expired. Contact reception to get a new one.';

  @override
  String get auth_booking_error_stay_finished =>
      'Your stay has already ended. Thank you for staying with us!';

  @override
  String get guest_access_other_device_title =>
      'Booking opened on another device';

  @override
  String get guest_access_other_device_message =>
      'This booking has been opened with the same code on another phone and is no longer available on this one. To keep using it here, enter the booking code again. If you do, the other device will lose access.';

  @override
  String get guest_access_other_device_action => 'Got it';

  @override
  String get auth_booking_error_booking_cancelled =>
      'This booking has been cancelled. If you think this is a mistake, please contact reception.';

  @override
  String get auth_booking_error_email_mismatch =>
      'The email does not match the booking. Please make sure it is the same email you used when booking.';

  @override
  String get auth_booking_error_generic =>
      'Could not verify the booking code. Please try again.';

  @override
  String get auth_booking_error_dismiss => 'Understood';

  @override
  String get auth_sheet_title => 'Access your booking';

  @override
  String get auth_sheet_subtitle =>
      'Enter your email and the code you received';

  @override
  String get auth_sheet_label_email => 'EMAIL';

  @override
  String get auth_sheet_hint_email => 'you@email.com';

  @override
  String get auth_sheet_label_code => 'BOOKING CODE';

  @override
  String get auth_sheet_hint_code => 'BF-XXXX-XXXX';

  @override
  String get auth_sheet_submit_button => 'Access my booking';

  @override
  String get auth_sheet_help_text =>
      'Don\'t have your code? Contact your accommodation';

  @override
  String get auth_admin_sheet_title => 'Private access';

  @override
  String get auth_admin_sheet_subtitle => 'BF-Stay authorized staff only';

  @override
  String get auth_admin_label_email => 'EMAIL';

  @override
  String get auth_admin_hint_email => 'admin@bfstay.com';

  @override
  String get auth_admin_label_password => 'PASSWORD';

  @override
  String get auth_admin_hint_password => '••••••••';

  @override
  String get auth_admin_error_unauthorized =>
      'You do not have access to this panel';

  @override
  String get auth_admin_submit_button => 'Access panel';

  @override
  String get guest_settings_title => 'Settings';

  @override
  String get guest_settings_section_language => 'Language';

  @override
  String get guest_settings_language_title => 'App language';

  @override
  String get guest_settings_language_subtitle =>
      'Select the interface language';

  @override
  String get guest_settings_section_legal => 'Legal';

  @override
  String get guest_settings_privacy_policy_title => 'Privacy Policy';

  @override
  String get guest_settings_privacy_policy_subtitle =>
      'View our privacy policy';

  @override
  String get guest_settings_privacy_open_error =>
      'Could not open the privacy policy';

  @override
  String get notification_channel_name => 'BF Stay Notifications';

  @override
  String get notification_channel_description => 'BF Stay notification channel';

  @override
  String get notification_checkin_validated_title => '✅ Check-in Validated';

  @override
  String get notification_checkin_validated_body =>
      'Your check-in has been successfully validated. Welcome!';

  @override
  String get notification_checkin_rejected_title => '❌ Check-in Rejected';

  @override
  String get notification_checkin_rejected_body =>
      'Your check-in has been rejected. Please review your documentation.';

  @override
  String notification_checkin_rejected_body_with_reason(String reason) {
    return 'Your check-in has been rejected: $reason';
  }

  @override
  String get notification_booking_cancelled_title => '🚫 Booking Cancelled';

  @override
  String get notification_booking_cancelled_body =>
      'Your booking has been cancelled. Contact reception.';

  @override
  String notification_booking_cancelled_body_with_reason(String reason) {
    return 'Your booking has been cancelled: $reason';
  }

  @override
  String get notification_checkin_status_update_title => '📋 Check-in Update';

  @override
  String notification_checkin_status_update_body(String status) {
    return 'Your check-in status has changed to: $status';
  }

  @override
  String get notification_admin_checkin_submitted_title =>
      '📝 New Pending Check-in';

  @override
  String notification_admin_checkin_submitted_body(
    String guestName,
    String unitName,
  ) {
    return '$guestName has submitted their check-in for $unitName. Pending review.';
  }

  @override
  String get guest_parking_title => 'Parking';

  @override
  String get guest_parking_available_singular => 'parking available';

  @override
  String get guest_parking_available_plural => 'parkings available';

  @override
  String get guest_parking_error_loading => 'Error loading';

  @override
  String get guest_parking_empty_title => 'No parkings';

  @override
  String get guest_parking_empty_subtitle =>
      'We will soon add information about nearby parking';

  @override
  String guest_parking_for_unit(String unitName) {
    return 'Parking for $unitName';
  }

  @override
  String guest_parking_gps_label(String label) {
    return 'GPS: $label';
  }

  @override
  String get guest_parking_info_zones_title => 'PARKING ZONES INFORMATION';

  @override
  String get guest_parking_plaza_arenal_title => 'PLAZA ARENAL PARKING';

  @override
  String get guest_parking_plaza_arenal_subtitle => 'About a 5-minute walk';

  @override
  String get guest_parking_plaza_arenal_content =>
      '• Paying via El Parking app: 6,95€/24h\n• Booking through their website: 8€/24h (minimum 24h)\n• Paying ticket at the machine: 16€/24h';

  @override
  String get guest_parking_centro_title => 'CITY CENTRE PARKING';

  @override
  String get guest_parking_centro_subtitle => 'O.R.A BLUE ZONE';

  @override
  String get guest_parking_centro_content =>
      '• Monday to Friday: 9:00 - 13:30 and 17:00 - 20:00\n• Saturday: 9:00 - 14:00\n• July and August: 9:00 - 14:00';

  @override
  String get guest_parking_free_zone_title => 'FREE PARKING ZONE';

  @override
  String get guest_parking_free_zone_subtitle => 'About a 10-minute walk';

  @override
  String get guest_parking_free_zone_content => 'Free rotating parking area.';

  @override
  String get guest_checkin_camera_not_available => 'No cameras available';

  @override
  String guest_checkin_camera_init_error(String error) {
    return 'Error initializing camera: $error';
  }

  @override
  String guest_checkin_camera_capture_error(String error) {
    return 'Capture error: $error';
  }

  @override
  String get guest_checkin_camera_scan_title => 'Scan Document';

  @override
  String get guest_checkin_camera_starting => 'Starting camera...';

  @override
  String get guest_checkin_camera_frame_hint =>
      'Frame the document inside the box';

  @override
  String get guest_checkin_camera_document_label => 'Identity Document';

  @override
  String get admin_chat_messages => 'Messages';

  @override
  String get admin_chat_conversation_deleted => 'Conversation deleted';

  @override
  String get admin_chat_empty_title => 'No conversations';

  @override
  String get admin_chat_empty_subtitle =>
      'Conversations with guests\nwill appear here';

  @override
  String get guest_chat_input_hint => 'Type a message...';

  @override
  String get admin_booking_detail_title => 'Booking Detail';

  @override
  String get admin_booking_not_found => 'Booking not found';

  @override
  String admin_booking_error(String error) {
    return 'Error: $error';
  }

  @override
  String admin_booking_error_validating(String error) {
    return 'Error validating: $error';
  }

  @override
  String admin_booking_error_rejecting(String error) {
    return 'Error rejecting: $error';
  }

  @override
  String admin_booking_error_validating_checkout(String error) {
    return 'Error validating check-out: $error';
  }

  @override
  String admin_booking_error_rejecting_checkout(String error) {
    return 'Error rejecting check-out: $error';
  }

  @override
  String admin_booking_error_closing(String error) {
    return 'Error closing booking: $error';
  }

  @override
  String admin_booking_error_cancelling(String error) {
    return 'Error cancelling booking: $error';
  }

  @override
  String admin_booking_error_deleting(String error) {
    return 'Error deleting booking: $error';
  }

  @override
  String admin_booking_error_updating(String error) {
    return 'Error updating: $error';
  }

  @override
  String get admin_booking_resend_error => 'Could not resend code';

  @override
  String get admin_booking_notification_sent =>
      'Notification sent successfully';

  @override
  String get admin_booking_notification_error => 'Error sending notification';

  @override
  String get admin_booking_code_resent => 'Code resent successfully';

  @override
  String get admin_booking_checkin_validated =>
      'Check-in validated successfully';

  @override
  String get admin_booking_checkin_rejected => 'Check-in rejected';

  @override
  String get admin_booking_checkout_validated =>
      'Check-out validated successfully';

  @override
  String get admin_booking_checkout_rejected => 'Check-out rejected';

  @override
  String get admin_booking_incidents_detected => 'Incidents detected';

  @override
  String get admin_booking_closed_successfully => 'Booking closed successfully';

  @override
  String get admin_booking_cancelled_successfully =>
      'Booking cancelled successfully';

  @override
  String get admin_booking_deleted_successfully =>
      'Booking deleted successfully';

  @override
  String get admin_booking_keybox_updated => 'Keybox code updated';

  @override
  String get admin_booking_already_closed_title => 'Booking already closed';

  @override
  String get admin_booking_already_closed_message =>
      'This booking is already closed.';

  @override
  String get admin_booking_already_cancelled_title =>
      'Booking already cancelled';

  @override
  String get admin_booking_already_cancelled_message =>
      'This booking is already cancelled.';

  @override
  String get admin_booking_cannot_delete_title => 'Cannot delete';

  @override
  String admin_booking_cannot_delete_message(String status) {
    return 'Cannot delete a booking in $status status.';
  }

  @override
  String get admin_booking_cancel_booking => 'Cancel Booking';

  @override
  String get admin_booking_cancel_booking_confirm =>
      'Are you sure you want to cancel this booking? This action cannot be undone.';

  @override
  String get admin_booking_no_keep => 'No, keep it';

  @override
  String get admin_booking_yes_cancel => 'Yes, cancel';

  @override
  String get admin_booking_delete_booking => 'Delete Booking';

  @override
  String get admin_booking_delete_confirm =>
      'Are you sure you want to completely delete this booking and all its data? This action is irreversible.';

  @override
  String get admin_booking_close_booking => 'Close Booking';

  @override
  String get admin_booking_close_confirm =>
      'Do you want to manually close this booking?';

  @override
  String get admin_booking_close_notes_hint => 'Closing notes (optional)';

  @override
  String get admin_booking_reject_checkout => 'Reject Check-out';

  @override
  String get admin_booking_reject_checkout_desc =>
      'Indicate the incidents detected to reject the check-out.';

  @override
  String get admin_booking_incidents_hint =>
      'Describe the incidents detected...';

  @override
  String get admin_booking_reject => 'Reject';

  @override
  String get admin_booking_reject_checkin => 'Reject Check-in';

  @override
  String get admin_booking_reject_checkin_desc =>
      'Indicate the reason for rejecting the check-in.';

  @override
  String get admin_booking_reject_reason_hint =>
      'Rejection reason (optional)...';

  @override
  String admin_booking_share_code_message(String code) {
    return 'Your access code is: $code';
  }

  @override
  String admin_booking_share_keybox_code(String code) {
    return 'Keybox code: $code';
  }

  @override
  String admin_booking_share_dates(String checkIn, String checkOut) {
    return 'Check-in: $checkIn | Check-out: $checkOut';
  }

  @override
  String get admin_booking_share_download_app => 'Download the app: BF Stay';

  @override
  String get admin_booking_edit_keybox_title => 'Keybox Code';

  @override
  String get admin_booking_edit_keybox_desc => 'Enter the keybox code';

  @override
  String get admin_booking_checkin_done => 'Check-in done';

  @override
  String get admin_booking_checkout_done => 'Check-out done';

  @override
  String get admin_booking_units_label => 'rooms';

  @override
  String get admin_booking_email_sent => 'Email sent';

  @override
  String get admin_booking_email_pending => 'Email pending';

  @override
  String get admin_booking_code_used => 'Code used';

  @override
  String get admin_booking_code_unused => 'Code unused';

  @override
  String get admin_booking_checkin_ok => 'Check-in OK';

  @override
  String get admin_booking_checkin_pending => 'Pending validation';

  @override
  String get admin_booking_checkin_in_progress => 'In progress';

  @override
  String get admin_booking_no_checkin => 'No check-in';

  @override
  String get admin_booking_guest_section => 'GUEST';

  @override
  String get admin_booking_guest_no_phone => 'No phone number';

  @override
  String get admin_booking_guest_edit_tooltip => 'Edit guest contact details';

  @override
  String get admin_booking_guest_edit_title => 'Edit contact details';

  @override
  String get admin_booking_guest_edit_desc =>
      'Correct the guest\'s email and phone number for this booking.';

  @override
  String get admin_booking_guest_edit_email_label => 'Email';

  @override
  String get admin_booking_guest_edit_phone_label => 'Phone';

  @override
  String get admin_booking_guest_edit_email_required =>
      'Enter the guest\'s email';

  @override
  String get admin_booking_guest_edit_email_invalid =>
      'The email format is not valid';

  @override
  String get admin_booking_guest_edit_saved => 'Guest contact details updated';

  @override
  String get admin_booking_guest_edit_access_reset_title => 'Access reset';

  @override
  String get admin_booking_guest_edit_access_reset_desc =>
      'The guest had already opened the booking with the previous email. They will need to sign in again with their booking code; their chat and notifications will be kept.';

  @override
  String get admin_booking_guest_edit_resend_title => 'Resend the access code?';

  @override
  String admin_booking_guest_edit_resend_desc(String email) {
    return 'The booking code will be sent to $email.';
  }

  @override
  String get admin_booking_guest_edit_resend_confirm => 'Resend';

  @override
  String get admin_booking_no_name => 'No name';

  @override
  String get admin_booking_reservation_section => 'RESERVATION';

  @override
  String get admin_booking_checkin_label => 'Check-in';

  @override
  String get admin_booking_checkout_label => 'Check-out';

  @override
  String get admin_booking_night_singular => 'night';

  @override
  String get admin_booking_night_plural => 'nights';

  @override
  String get admin_booking_years_label => 'years';

  @override
  String get admin_booking_rooms_section => 'Rooms';

  @override
  String get admin_booking_wifi_label => 'WiFi';

  @override
  String get admin_booking_wifi_network_label => 'Network:';

  @override
  String get admin_booking_wifi_password_label => 'Password:';

  @override
  String get admin_booking_wifi_password_clipboard => 'WiFi Password';

  @override
  String get admin_booking_access_code_label => 'Access Code';

  @override
  String get admin_booking_access_code_clipboard => 'Access Code';

  @override
  String get admin_booking_access_instructions_label => 'Access Instructions';

  @override
  String get admin_booking_access_codes_section => 'ACCESS CODES';

  @override
  String get admin_booking_reservation_code_label => 'Reservation Code';

  @override
  String get admin_booking_share_button => 'Share';

  @override
  String get admin_booking_keybox_not_set => 'Not configured';

  @override
  String get admin_booking_keybox_code_label => 'Keybox Code';

  @override
  String get admin_booking_keybox_code_clipboard => 'Keybox Code';

  @override
  String get admin_booking_checkin_not_started => 'Check-in not started';

  @override
  String get admin_booking_checkin_validated_status => 'Check-in validated';

  @override
  String get admin_booking_checkin_rejected_status => 'Check-in rejected';

  @override
  String get admin_booking_checkin_pending_validation => 'Pending validation';

  @override
  String get admin_booking_checkin_in_progress_status => 'Check-in in progress';

  @override
  String get admin_booking_checkin_section => 'CHECK-IN';

  @override
  String get admin_booking_docs_pending => 'documents pending';

  @override
  String get admin_booking_auto_validate_title => 'Auto-validate check-in';

  @override
  String get admin_booking_auto_validate_subtitle =>
      'The guest\'s check-in will be validated automatically at any time, without manual review';

  @override
  String admin_booking_auto_validate_night_note(String time) {
    return 'From $time on the arrival date, check-in is always auto-validated, even with this switch off.';
  }

  @override
  String admin_booking_auto_validate_deposit_note(String time) {
    return 'Deposit pending: the check-in will not be auto-validated (not even at $time) until it is marked as paid or waived.';
  }

  @override
  String get admin_booking_auto_validate_enabled =>
      'Check-in auto-validation enabled';

  @override
  String get admin_booking_auto_validate_disabled =>
      'Check-in auto-validation disabled';

  @override
  String get admin_booking_auto_validate_applied_now =>
      'Auto-validation enabled: the pending check-in has been validated';

  @override
  String admin_booking_auto_validate_error(String error) {
    return 'Error changing auto-validation: $error';
  }

  @override
  String get admin_traveller_form_title => 'Traveller registration form';

  @override
  String get admin_traveller_form_subtitle =>
      'The guest will fill in the official form (RD 933/2021) instead of only uploading photos of their ID';

  @override
  String get admin_traveller_form_locked_note =>
      'The check-in has already been submitted: the check-in method can no longer be changed.';

  @override
  String get admin_traveller_form_load_error =>
      'Could not load the form status.';

  @override
  String get admin_traveller_form_enable_title =>
      'Enable the registration form?';

  @override
  String get admin_traveller_form_enable_body =>
      'The guest will see the traveller registration form in their check-in: personal details, address, contact and the signature of every guest aged 14 or over.';

  @override
  String get admin_traveller_form_enable_button => 'Enable';

  @override
  String get admin_traveller_form_disable_title =>
      'Disable the registration form?';

  @override
  String get admin_traveller_form_disable_body =>
      'The guest will go back to the check-in with ID photos. Any data already entered is kept.';

  @override
  String get admin_traveller_form_disable_button => 'Disable';

  @override
  String get admin_traveller_form_enabled => 'Registration form enabled';

  @override
  String get admin_traveller_form_disabled => 'Registration form disabled';

  @override
  String get admin_traveller_form_error_title => 'Could not change it';

  @override
  String admin_traveller_form_error(String error) {
    return 'Could not change the registration form: $error';
  }

  @override
  String get guest_traveller_title => 'Traveller registration';

  @override
  String get guest_traveller_step_identification => 'Identification';

  @override
  String get guest_traveller_step_residence => 'Residence and contact';

  @override
  String get guest_traveller_step_review => 'Review and signature';

  @override
  String guest_traveller_step_counter(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get guest_traveller_intro =>
      'Spanish law (Royal Decree 933/2021) requires the details of every guest to be registered. Please fill in the details of each person.';

  @override
  String guest_traveller_guest_n(int number) {
    return 'Guest $number';
  }

  @override
  String get guest_traveller_primary_badge => 'Main guest';

  @override
  String get guest_traveller_add_guest => 'Add guest';

  @override
  String get guest_traveller_remove_guest => 'Remove';

  @override
  String get guest_traveller_document_type => 'Document type';

  @override
  String get guest_traveller_doc_dni => 'Spanish ID (DNI)';

  @override
  String get guest_traveller_doc_nie => 'NIE / TIE';

  @override
  String get guest_traveller_doc_passport => 'Passport';

  @override
  String get guest_traveller_doc_other => 'Other';

  @override
  String get guest_traveller_first_name => 'First name';

  @override
  String get guest_traveller_last_name_1 => 'First surname';

  @override
  String get guest_traveller_last_name_2 => 'Second surname';

  @override
  String get guest_traveller_sex => 'Sex';

  @override
  String get guest_traveller_sex_male => 'Male';

  @override
  String get guest_traveller_sex_female => 'Female';

  @override
  String get guest_traveller_sex_other => 'Other';

  @override
  String get guest_traveller_birth_date => 'Date of birth';

  @override
  String guest_traveller_age_on_checkin(int age) {
    return '$age years old on arrival day';
  }

  @override
  String get guest_traveller_nationality => 'Nationality';

  @override
  String get guest_traveller_document_number => 'Document number';

  @override
  String get guest_traveller_support_number => 'Support number';

  @override
  String get guest_traveller_support_help_dni =>
      'On the DNI: the 9-character code next to “IDESP”';

  @override
  String get guest_traveller_support_help_nie =>
      'On the TIE: the 9-character code next to “IXESP”';

  @override
  String get guest_traveller_document_optional_minor =>
      'The document is optional for minors';

  @override
  String get guest_traveller_legacy_notice =>
      'Check your name: enter your first name and each surname separately.';

  @override
  String get guest_traveller_photo_button =>
      'Add a photo of the document (optional)';

  @override
  String get guest_traveller_photo_added => 'Document photo added';

  @override
  String get guest_traveller_photo_note =>
      'Photos are marked “COPIA” (copy) and deleted automatically.';

  @override
  String get guest_traveller_minor_section => 'Minor';

  @override
  String get guest_traveller_responsible => 'Responsible adult';

  @override
  String get guest_traveller_no_adults =>
      'First fill in the details of an adult and tap “Next”.';

  @override
  String get guest_traveller_relationship => 'Relationship';

  @override
  String get guest_traveller_rel_parent => 'Father / mother';

  @override
  String get guest_traveller_rel_grandparent => 'Grandfather / grandmother';

  @override
  String get guest_traveller_rel_sibling => 'Brother / sister';

  @override
  String get guest_traveller_rel_uncle_aunt => 'Uncle / aunt';

  @override
  String get guest_traveller_rel_cousin => 'Cousin';

  @override
  String get guest_traveller_rel_legal_guardian => 'Legal guardian';

  @override
  String get guest_traveller_rel_other => 'Other';

  @override
  String get guest_traveller_residence_inherited_note =>
      'If you leave the address empty, the responsible adult’s address will be used.';

  @override
  String get guest_traveller_residence_section => 'Usual address';

  @override
  String get guest_traveller_address => 'Address';

  @override
  String get guest_traveller_city => 'Town / city';

  @override
  String get guest_traveller_postal_code => 'Postcode';

  @override
  String get guest_traveller_country => 'Country of residence';

  @override
  String get guest_traveller_contact_section => 'Contact';

  @override
  String get guest_traveller_contact_note =>
      'Enter at least one phone number or an email address.';

  @override
  String get guest_traveller_mobile => 'Mobile phone';

  @override
  String get guest_traveller_landline => 'Landline';

  @override
  String get guest_traveller_email => 'Email';

  @override
  String get guest_traveller_error_required => 'Required';

  @override
  String get guest_traveller_error_invalid => 'Not valid';

  @override
  String get guest_traveller_error_responsible_not_adult =>
      'The responsible person must be an adult';

  @override
  String get guest_traveller_country_search => 'Search country';

  @override
  String get guest_traveller_review_intro =>
      'Check the details. Every guest aged 14 or over signs their own registration form; children under 14 are included in their responsible adult’s form.';

  @override
  String get guest_traveller_privacy_title => 'Data protection';

  @override
  String get guest_traveller_privacy_body =>
      'Grupo Hotelero BF, as data controller, collects these details to comply with the legal obligation to register travellers (Royal Decree 933/2021). They are kept for three years from the end of the stay and are only disclosed to the authorities when required by law. You can exercise your rights of access, rectification and the other GDPR rights by contacting the establishment.';

  @override
  String get guest_traveller_signature_meaning =>
      'By signing you confirm that the details in your form are correct. Your signature is not consent for any other use.';

  @override
  String get guest_traveller_edit => 'Edit';

  @override
  String get guest_traveller_signed => 'Form signed';

  @override
  String get guest_traveller_sign_title => 'Registration form signature';

  @override
  String get guest_traveller_sign_hint =>
      'Sign with your finger inside the box';

  @override
  String get guest_traveller_sign_button => 'Sign form';

  @override
  String get guest_traveller_clear => 'Clear';

  @override
  String guest_traveller_covered_by(String name) {
    return 'Included in $name’s form';
  }

  @override
  String get guest_traveller_pending_responsible_signature =>
      'Their responsible adult will sign';

  @override
  String get guest_traveller_issues_title => 'Still missing:';

  @override
  String guest_traveller_minors_in_form(String names) {
    return 'Includes: $names';
  }

  @override
  String get guest_traveller_back => 'Back';

  @override
  String get guest_traveller_next => 'Next';

  @override
  String get guest_traveller_submit => 'Submit check-in';

  @override
  String get guest_traveller_submit_pending =>
      'Some details or signatures are missing';

  @override
  String get guest_traveller_error_title => 'Could not complete';

  @override
  String get guest_traveller_error_generic =>
      'Something went wrong. Check your connection and try again.';

  @override
  String get guest_traveller_error_locked =>
      'The check-in has already been submitted and cannot be changed.';

  @override
  String get guest_traveller_error_incomplete =>
      'Some details or signatures are missing from the registration.';

  @override
  String get guest_traveller_error_not_allowed =>
      'This booking does not have the registration form enabled. Please contact the accommodation.';

  @override
  String get guest_traveller_error_invalid_data =>
      'Some details have an invalid format. Please check them.';

  @override
  String get guest_traveller_error_missing_documents =>
      'A guest\'s document photo is missing. Add it and submit the check-in again.';

  @override
  String get guest_traveller_load_error =>
      'Could not load the registration details.';

  @override
  String get guest_traveller_retry => 'Retry';

  @override
  String get admin_booking_validate_button => 'Validate';

  @override
  String get admin_booking_reject_button => 'Reject';

  @override
  String get admin_booking_internal_notes_section => 'INTERNAL NOTES';

  @override
  String get admin_booking_closed_status => 'Booking closed';

  @override
  String get admin_booking_checkout_validated_status => 'Check-out validated';

  @override
  String get admin_booking_checkout_incidents_status =>
      'Check-out with incidents';

  @override
  String get admin_booking_checkout_requested_status => 'Check-out requested';

  @override
  String get admin_booking_checkout_pending_status => 'Check-out pending';

  @override
  String get admin_booking_checkout_section => 'CHECK-OUT';

  @override
  String get admin_booking_requested_label => 'Requested:';

  @override
  String get admin_booking_notes_label => 'Notes:';

  @override
  String get admin_booking_incidents_button => 'Incidents';

  @override
  String get admin_booking_close_booking_button => 'Close Booking';

  @override
  String get admin_booking_close_booking_description =>
      'The guest has not requested check-out. You can manually close the booking.';

  @override
  String get admin_booking_signature_section => 'HOLDER SIGNATURE';

  @override
  String get admin_booking_signature_unavailable => 'Signature unavailable';

  @override
  String get admin_booking_actions_section => 'ACTIONS';

  @override
  String get admin_booking_resend_code_title => 'Resend code by email';

  @override
  String get admin_booking_last_sent_label => 'Last sent:';

  @override
  String get admin_booking_na => 'N/A';

  @override
  String get admin_booking_not_sent_yet => 'Not sent yet';

  @override
  String get admin_booking_room_ready_title => 'Room ready';

  @override
  String get admin_booking_room_ready_subtitle =>
      'Notify the guest that the room is ready and they can access';

  @override
  String get admin_booking_cancel_booking_title => 'Cancel booking';

  @override
  String get admin_booking_cancel_booking_subtitle =>
      'Mark the booking as cancelled';

  @override
  String get admin_booking_reactivate_booking_title => 'Reactivate booking';

  @override
  String get admin_booking_reactivate_booking_subtitle =>
      'Set the booking back to confirmed';

  @override
  String get admin_booking_reactivate_booking_confirm =>
      'The booking will go back to confirmed and the guest will be able to access it again. Do you want to reactivate it?';

  @override
  String get admin_booking_reactivate_action => 'Activate';

  @override
  String get admin_booking_yes_reactivate => 'Yes, reactivate';

  @override
  String get admin_booking_reactivated_successfully =>
      'Booking reactivated successfully';

  @override
  String get admin_booking_cannot_reactivate_title => 'Booking not cancelled';

  @override
  String get admin_booking_cannot_reactivate_message =>
      'Only cancelled bookings can be reactivated.';

  @override
  String admin_booking_error_reactivating(String error) {
    return 'Error reactivating booking: $error';
  }

  @override
  String get admin_booking_delete_booking_title => 'Delete booking';

  @override
  String get admin_booking_delete_booking_subtitle =>
      'Completely delete the booking and its data (only if not finalized)';

  @override
  String get admin_dashboard_admin_title => 'BF-Stay Admin';

  @override
  String get admin_dashboard_tab_summary => 'Summary';

  @override
  String get admin_dashboard_tab_bookings => 'Bookings';

  @override
  String get admin_dashboard_tab_checkins => 'Check-ins';

  @override
  String get admin_dashboard_tab_invoices => 'Invoices';

  @override
  String get admin_dashboard_tab_marketing => 'Marketing';

  @override
  String get admin_dashboard_tab_properties => 'Properties';

  @override
  String get guest_reviews_title => 'Reseñas';

  @override
  String get guest_reviews_write_review => 'Escribir reseña';

  @override
  String get guest_reviews_published => 'Reseña publicada correctamente';

  @override
  String get guest_reviews_publishing => 'Publicando reseña...';

  @override
  String get guest_reviews_updating => 'Actualizando reseña...';

  @override
  String get guest_reviews_deleting => 'Eliminando reseña...';

  @override
  String get guest_reviews_loading => 'Cargando reseñas...';

  @override
  String get guest_reviews_delete_review => 'Eliminar reseña';

  @override
  String get guest_reviews_delete_confirm =>
      '¿Estás seguro de que quieres eliminar tu reseña? Esta acción no se puede deshacer.';

  @override
  String get guest_reviews_filter_all => 'Todas';

  @override
  String get guest_reviews_edit_review => 'Editar reseña';

  @override
  String get guest_reviews_new_review => 'Nueva reseña';

  @override
  String get guest_reviews_updated => 'Reseña actualizada';

  @override
  String get guest_reviews_info_public =>
      'Tu reseña será pública y ayudará a otros huéspedes a tomar decisiones.';

  @override
  String get guest_reviews_your_rating => 'Tu valoración';

  @override
  String get guest_reviews_tap_stars => 'Toca las estrellas para puntuar';

  @override
  String get guest_reviews_rating_1 => 'Muy malo';

  @override
  String get guest_reviews_rating_2 => 'Malo';

  @override
  String get guest_reviews_rating_3 => 'Regular';

  @override
  String get guest_reviews_rating_4 => 'Bueno';

  @override
  String get guest_reviews_rating_5 => 'Excelente';

  @override
  String get guest_reviews_title_label => 'Título (opcional)';

  @override
  String get guest_reviews_title_hint => 'Resume tu experiencia en una frase';

  @override
  String get guest_reviews_comment_required =>
      'Por favor, escribe un comentario';

  @override
  String get guest_reviews_comment_min_length =>
      'El comentario debe tener al menos 10 caracteres';

  @override
  String get guest_reviews_comment_label => 'Tu comentario *';

  @override
  String get guest_reviews_comment_hint => 'Cuéntanos tu experiencia...';

  @override
  String get guest_reviews_save_changes => 'Guardar cambios';

  @override
  String get guest_reviews_publish_review => 'Publicar reseña';

  @override
  String get guest_reviews_select_rating =>
      'Por favor, selecciona una puntuación';

  @override
  String get guest_reviews_saving => 'Guardando...';

  @override
  String get guest_alojamientos_title => 'Our Accommodations';

  @override
  String get guest_alojamientos_error_title => 'Error loading';

  @override
  String get guest_alojamientos_empty_title => 'No accommodations';

  @override
  String get guest_alojamientos_empty_subtitle =>
      'No accommodations available at this time';

  @override
  String guest_alojamientos_room_count(int count) {
    return '$count rooms';
  }

  @override
  String get guest_alojamiento_detail_title => 'Details';

  @override
  String get guest_alojamiento_units_available => 'Available units';

  @override
  String get guest_alojamiento_no_units => 'No units available';

  @override
  String get guest_alojamiento_location => 'Location';

  @override
  String get guest_alojamiento_common_areas => 'Common Areas';

  @override
  String get guest_alojamiento_shared_spaces => 'Shared spaces';

  @override
  String get guest_alojamiento_common_areas_subtitle =>
      'Enjoy the hotel\'s common areas';

  @override
  String get guest_alojamiento_no_photos => 'No photos';

  @override
  String get guest_alojamiento_no_photos_subtitle =>
      'No common area photos found';

  @override
  String guest_alojamiento_photos_count(int count) {
    return '$count photos';
  }

  @override
  String get guest_alojamiento_hotel_rooms_title => 'Hotel Boutique Jerez';

  @override
  String get guest_alojamiento_no_rooms => 'No rooms';

  @override
  String get guest_alojamiento_no_rooms_subtitle =>
      'No rooms available at this time';

  @override
  String get guest_alojamiento_rooms => 'Rooms';

  @override
  String get guest_alojamiento_features => 'Features';

  @override
  String get guest_alojamiento_feature_flexible_checkin => 'Flexible check-in';

  @override
  String get guest_alojamiento_feature_wifi => 'Free WiFi';

  @override
  String get guest_alojamiento_feature_ac => 'Air conditioning';

  @override
  String get guest_alojamiento_description => 'Description';

  @override
  String guest_alojamiento_description_text(String unitType) {
    return 'Discover this fully equipped $unitType to make your stay as comfortable as possible. It has everything you need to enjoy Jerez at your own pace.';
  }

  @override
  String get guest_alojamiento_services => 'Included services';

  @override
  String get guest_alojamiento_service_kitchen => 'Equipped kitchen';

  @override
  String get guest_alojamiento_service_washer => 'Washing machine';

  @override
  String get guest_alojamiento_service_tv => 'Smart TV';

  @override
  String get guest_alojamiento_service_bedding => 'Bedding';

  @override
  String get guest_alojamiento_service_towels => 'Towels';

  @override
  String get guest_alojamiento_service_coffee => 'Coffee maker';

  @override
  String get guest_alojamiento_access_info => 'Access information';

  @override
  String get guest_alojamiento_box_location => 'Box location';

  @override
  String get guest_alojamiento_access_instructions => 'Access instructions';

  @override
  String get guest_house_rules_title => 'House Rules';

  @override
  String get guest_house_rules_subtitle =>
      'Check the rules and recommendations';

  @override
  String get guest_house_rules_empty_title => 'No rules';

  @override
  String get guest_house_rules_empty_subtitle =>
      'This accommodation has no registered rules';

  @override
  String get guest_normas_title => 'Rules';

  @override
  String get guest_normas_hotel_title => 'Hotel Rules';

  @override
  String get guest_normas_apartment_title => 'Apartment Rules';

  @override
  String get guest_normas_not_available => 'No rules available';

  @override
  String get guest_normas_image_error => 'Could not load the image';

  @override
  String get guest_normas_generic_error => 'An error has occurred';

  @override
  String get guest_que_ver_title => 'What to see?';

  @override
  String get guest_que_ver_clear_filters => 'Clear';

  @override
  String guest_que_ver_places_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get guest_que_ver_no_results => 'No results';

  @override
  String get guest_que_ver_no_places => 'No places';

  @override
  String get guest_que_ver_try_filters => 'Try changing the search filters';

  @override
  String get guest_que_ver_coming_soon => 'We will soon add new places';

  @override
  String get guest_que_ver_error_loading => 'Error loading the place';

  @override
  String get guest_que_ver_place_not_found => 'Place not found';

  @override
  String get guest_que_ver_about_place => 'About this place';

  @override
  String get guest_que_ver_address => 'Address';

  @override
  String get guest_que_ver_best_time => 'Best time to visit';

  @override
  String get guest_que_ver_location => 'Location';

  @override
  String get guest_que_ver_practical_info => 'Practical information';

  @override
  String get guest_que_ver_tips => 'Tips';

  @override
  String get guest_que_ver_free_entry => 'Free entry';

  @override
  String get guest_que_ver_how_to_get => 'How to get there';

  @override
  String get guest_que_ver_copy_link => 'Copy link';

  @override
  String get guest_que_ver_official_web => 'Official website';

  @override
  String get guest_que_ver_link_copied => 'Link copied to clipboard';

  @override
  String get guest_reviews_verified => 'Verified';

  @override
  String get guest_reviews_show_less => 'Show less';

  @override
  String get guest_reviews_show_more => 'Show more';

  @override
  String get guest_reviews_empty_title => 'No reviews yet';

  @override
  String get guest_reviews_empty_subtitle =>
      'Be the first to share your experience';

  @override
  String get guest_reviews_write_first => 'Write review';

  @override
  String guest_reviews_filter_empty_title(String filter) {
    return 'No results for $filter';
  }

  @override
  String get guest_reviews_filter_empty_subtitle =>
      'Try selecting another filter';

  @override
  String get guest_reviews_clear_filter => 'Clear filter';

  @override
  String guest_reviews_count_label(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '1 review',
    );
    return '$_temp0';
  }

  @override
  String get guest_reviews_no_reviews_title => 'No reviews yet';

  @override
  String get guest_reviews_be_first => 'Be the first';

  @override
  String get guest_access_no_booking => 'Booking not found';

  @override
  String get guest_access_error_loading => 'Error loading access data';

  @override
  String get guest_access_title => 'Access';

  @override
  String get guest_access_no_codes => 'No access codes available';

  @override
  String get guest_access_codes_title => 'Access Codes';

  @override
  String get guest_access_codes_subtitle =>
      'Use these codes to access your accommodation';

  @override
  String get guest_access_main_code => 'Main code';

  @override
  String get guest_access_main_door => 'Main door';

  @override
  String guest_access_valid_period(String from, String until) {
    return 'Valid from $from to $until';
  }

  @override
  String get guest_access_wifi_title => 'WiFi';

  @override
  String get guest_access_wifi_network => 'Network:';

  @override
  String get guest_access_wifi_password => 'Password:';

  @override
  String get guest_access_password_copied => 'Password copied to clipboard';

  @override
  String get guest_access_other_accesses => 'Other accesses';

  @override
  String get guest_access_instructions => 'Access instructions';

  @override
  String get guest_guide_title => 'Stay Guide';

  @override
  String get guest_guide_subtitle => 'All the information about your stay';

  @override
  String get guest_guide_contact => 'Contact';

  @override
  String get guest_guide_phone_1 => 'Phone 1';

  @override
  String get guest_guide_phone_2 => 'Phone 2';

  @override
  String get guest_guide_your_data => 'Your Data';

  @override
  String get guest_guide_accommodation => 'Accommodation';

  @override
  String get guest_guide_property => 'Property';

  @override
  String get guest_guide_checkin => 'Check-in';

  @override
  String get guest_guide_checkout => 'Check-out';

  @override
  String get guest_guide_guests => 'Guests';

  @override
  String get guest_guide_services => 'Services';

  @override
  String get guest_guide_wifi => 'WiFi';

  @override
  String get guest_guide_laundry => 'Laundry';

  @override
  String get guest_guide_laundry_desc => 'Laundry service available';

  @override
  String get guest_guide_jacuzzi => 'Jacuzzi';

  @override
  String get guest_guide_ac => 'Air Conditioning';

  @override
  String get guest_guide_ac_title => 'Air Conditioning';

  @override
  String get guest_guide_ac_desc => 'Climate control in your accommodation';

  @override
  String get guest_guide_tv => 'TV';

  @override
  String get guest_guide_tv_title => 'Television';

  @override
  String get guest_guide_tv_desc => 'Smart TV with channels and apps';

  @override
  String get guest_guide_not_available => 'Not available';

  @override
  String get guest_guide_wifi_desc => 'WiFi connection included';

  @override
  String get guest_guide_house_rules => 'House Rules';

  @override
  String get guest_guide_rule_checkin => 'Check-in from 4:00 PM';

  @override
  String guest_guide_rule_checkout(String time) {
    return 'Check-out before $time';
  }

  @override
  String get guest_guide_rule_no_smoking => 'No smoking';

  @override
  String get guest_guide_rule_no_parties => 'No parties allowed';

  @override
  String get guest_guide_rule_no_pets => 'No pets allowed';

  @override
  String get guest_notifications_title => 'Notifications';

  @override
  String get guest_notifications_delete_all => 'Delete all';

  @override
  String get guest_notifications_delete_all_title => 'Delete all notifications';

  @override
  String get guest_notifications_delete_all_confirm =>
      'Are you sure you want to delete all notifications? This action cannot be undone.';

  @override
  String guest_notifications_unread_count(int count) {
    return '$count unread';
  }

  @override
  String get guest_notifications_mark_all => 'Mark all as read';

  @override
  String get guest_notifications_empty_title => 'No notifications';

  @override
  String get guest_notifications_empty_subtitle =>
      'Notifications about your stay will appear here';

  @override
  String get guest_notifications_read => 'Read';

  @override
  String get guest_romantic_title => 'Romantic Pack';

  @override
  String get guest_romantic_surprise => 'Surprise your partner';

  @override
  String get guest_romantic_unforgettable => 'Create an unforgettable moment';

  @override
  String get guest_romantic_includes => 'What\'s included?';

  @override
  String get guest_romantic_decoration_title => 'Romantic Decoration';

  @override
  String get guest_romantic_decoration_desc =>
      'Rose petals, candles and special room decoration';

  @override
  String get guest_romantic_choose_title => 'Choose your detail';

  @override
  String get guest_romantic_choose_desc =>
      'Bottle of cava or artisan chocolate to accompany the evening';

  @override
  String get guest_romantic_basic_pack => 'Basic Romantic Pack';

  @override
  String get guest_romantic_price => '€20.00';

  @override
  String get guest_romantic_book_now => 'Book Now';

  @override
  String get guest_romantic_customize =>
      'Or customize with extras when booking';

  @override
  String get guest_romantic_redirect =>
      'You will be redirected to the website to complete the Romantic Pack reservation. Continue?';

  @override
  String get guest_romantic_how_to => 'How to book?';

  @override
  String get guest_romantic_step_1 => 'Select the Romantic Pack';

  @override
  String get guest_romantic_step_2 => 'Customize the details';

  @override
  String get guest_romantic_step_3 => 'Complete the reservation online';

  @override
  String get guest_romantic_step_4 => 'Enjoy the surprise';

  @override
  String get guest_romantic_note =>
      'The decoration is prepared during your absence so it comes as a complete surprise.';

  @override
  String get guest_romantic_deadline_info =>
      'It must be requested at least 24 h before your check-in. One request per booking.';

  @override
  String get guest_romantic_already_requested => 'Already requested';

  @override
  String get guest_romantic_already_requested_desc =>
      'You have already requested the Romantic Pack for this booking. If you need to change anything, message us in the chat.';

  @override
  String get guest_romantic_deadline_passed => 'Too late';

  @override
  String get guest_romantic_deadline_passed_desc =>
      'The Romantic Pack must be requested at least 24 hours before your check-in.';

  @override
  String get guest_romantic_blocked_title => 'Request unavailable';

  @override
  String get guest_jacuzzi_title => 'Jacuzzi';

  @override
  String get guest_jacuzzi_rules_title => 'Usage Rules';

  @override
  String get guest_jacuzzi_subtitle => 'Relax and enjoy';

  @override
  String get guest_jacuzzi_power => 'Power';

  @override
  String get guest_jacuzzi_power_step_1 =>
      'Pulsa el botón POWER para encender el jacuzzi';

  @override
  String get guest_jacuzzi_power_step_2 => 'Espera a que el panel se ilumine';

  @override
  String get guest_jacuzzi_power_step_3 =>
      'Selecciona la temperatura deseada con los botones + y -';

  @override
  String get guest_jacuzzi_lock => 'Panel Lock';

  @override
  String get guest_jacuzzi_lock_step_1 =>
      'Para evitar activaciones accidentales, puedes bloquear el panel de control';

  @override
  String get guest_jacuzzi_lock_unlock => 'Unlock';

  @override
  String get guest_jacuzzi_lock_unlock_step =>
      'Press and hold the LOCK button for 3 seconds';

  @override
  String get guest_jacuzzi_lock_manual => 'Manual Lock';

  @override
  String get guest_jacuzzi_lock_manual_step =>
      'Press and hold the LOCK button for 3 seconds to activate';

  @override
  String get guest_jacuzzi_ozone => 'Ozone Function';

  @override
  String get guest_jacuzzi_ozone_intro =>
      'The ozone system helps keep the water clean and disinfected automatically.';

  @override
  String get guest_jacuzzi_ozone_step_1 => 'Pulsa el botón OZONE en el panel';

  @override
  String get guest_jacuzzi_ozone_step_2 => 'Se activará la luz indicadora';

  @override
  String get guest_jacuzzi_ozone_step_3 =>
      'El sistema se ejecutará durante 30 minutos';

  @override
  String get guest_jacuzzi_ozone_step_4 =>
      'Se desactivará automáticamente al finalizar';

  @override
  String guest_jacuzzi_ozone_note(String note) {
    return 'Nota: $note';
  }

  @override
  String get guest_jacuzzi_massage => 'Massage Functions';

  @override
  String get guest_jacuzzi_air_jets => 'Air Jets';

  @override
  String get guest_jacuzzi_air_step_1 =>
      'Pulsa el botón AIR para activar los jets de aire';

  @override
  String get guest_jacuzzi_air_step_2 =>
      'Ajusta la intensidad con los botones + y -';

  @override
  String get guest_jacuzzi_air_step_3 =>
      'Los jets crearán burbujas suaves en el agua';

  @override
  String get guest_jacuzzi_air_step_4 => 'Pulsa de nuevo para desactivar';

  @override
  String get guest_jacuzzi_water_jets => 'Water Jets';

  @override
  String get guest_jacuzzi_water_step_1 =>
      'Pulsa el botón JET para activar los jets de agua';

  @override
  String get guest_jacuzzi_water_step_2 =>
      'Los jets de agua proporcionan un masaje más intenso';

  @override
  String get guest_jacuzzi_water_step_3 =>
      'Dirige los jets hacia las zonas de tensión muscular';

  @override
  String get guest_jacuzzi_water_step_4 => 'Pulsa de nuevo para desactivar';

  @override
  String get guest_jacuzzi_important => 'Important';

  @override
  String get guest_jacuzzi_water_level_info =>
      'The water level must always be above the jets for proper functioning.';

  @override
  String get guest_jacuzzi_low_water_title => 'If the level is low:';

  @override
  String get guest_jacuzzi_low_water_stop => 'Stop the jacuzzi immediately';

  @override
  String get guest_jacuzzi_low_water_icon =>
      'Check the warning icon on the panel';

  @override
  String get guest_jacuzzi_low_water_resume =>
      'Fill with water to cover the jets before resuming.';

  @override
  String get guest_jacuzzi_water_responsibility => 'Responsible Water Use';

  @override
  String get guest_jacuzzi_water_refill_info =>
      'The jacuzzi has a considerable water capacity. Please use it responsibly.';

  @override
  String get guest_jacuzzi_capacity => 'Capacity:';

  @override
  String get guest_jacuzzi_capacity_liters => '800 liters';

  @override
  String get guest_jacuzzi_water_regulation =>
      'Filling and draining the jacuzzi is regulated by local water usage regulations.';

  @override
  String get guest_jacuzzi_thanks =>
      'Thank you for your collaboration in responsible water use.';

  @override
  String get guest_physical_registration_title => 'Physical Registration';

  @override
  String get guest_physical_registration_header => 'Registration at Reception';

  @override
  String get guest_physical_registration_subtitle =>
      'Complete your registration in person';

  @override
  String get guest_physical_registration_instructions => 'Instructions';

  @override
  String get guest_physical_registration_step_1_title => 'Acude a recepción';

  @override
  String get guest_physical_registration_step_1_desc =>
      'Dirígete a la recepción del hotel durante el horario de atención';

  @override
  String get guest_physical_registration_step_2_title =>
      'Presenta tu documento';

  @override
  String get guest_physical_registration_step_2_desc =>
      'Muestra tu documento de identidad original (DNI, pasaporte o carnet de conducir)';

  @override
  String get guest_physical_registration_step_3_title => 'Firma el registro';

  @override
  String get guest_physical_registration_step_3_desc =>
      'Firma el documento de registro de entrada';

  @override
  String get guest_physical_registration_step_4_title => 'Recibe tu llave';

  @override
  String get guest_physical_registration_step_4_desc =>
      'Te entregaremos la llave de tu habitación';

  @override
  String get guest_physical_registration_schedule => 'Reception Hours';

  @override
  String get guest_physical_registration_schedule_hours => 'Business hours';

  @override
  String get guest_physical_registration_schedule_days => 'Monday to Friday';

  @override
  String get guest_physical_registration_documents => 'Accepted Documents';

  @override
  String get guest_physical_registration_doc_dni => 'DNI';

  @override
  String get guest_physical_registration_doc_passport => 'Passport';

  @override
  String get guest_physical_registration_doc_license => 'Driver\'s license';

  @override
  String get guest_checkin_child_no_data => 'Under 14, no data required';

  @override
  String get guest_checkin_holder => 'Primary';

  @override
  String get guest_checkin_full_name => 'Full name';

  @override
  String get guest_checkin_email => 'Email';

  @override
  String get guest_checkin_phone => 'Phone';

  @override
  String guest_checkin_young(int age) {
    return 'Minor ($age years old)';
  }

  @override
  String guest_checkin_adult(int number) {
    return 'Adult $number';
  }

  @override
  String guest_checkin_guest(int number) {
    return 'Guest $number';
  }

  @override
  String get guest_checkin_document_id => 'Identity document';

  @override
  String get guest_checkin_upload_document => 'Upload document';

  @override
  String get guest_checkin_document => 'Document';

  @override
  String get guest_checkin_missing_photo => 'Document photo missing';

  @override
  String get guest_checkin_upload_document_title => 'Upload Document';

  @override
  String get guest_checkin_document_type => 'Document type';

  @override
  String get guest_checkin_document_number => 'Document number';

  @override
  String get guest_checkin_document_photo => 'Document photo';

  @override
  String get guest_checkin_document_type_dni => 'DNI';

  @override
  String get guest_checkin_document_type_nie => 'NIE';

  @override
  String get guest_checkin_document_type_passport => 'Passport';

  @override
  String get guest_checkin_document_side_front => 'Front';

  @override
  String get guest_checkin_document_side_back => 'Back';

  @override
  String get guest_checkin_document_passport_page => 'Data page';

  @override
  String get guest_checkin_image_captured => 'Image captured';

  @override
  String get guest_checkin_tap_to_capture => 'Tap to capture document';

  @override
  String get guest_checkin_camera_or_gallery => 'Camera or gallery';

  @override
  String get guest_checkin_select_source => 'Select source';

  @override
  String get guest_checkin_camera => 'Camera';

  @override
  String get guest_checkin_gallery => 'Gallery';

  @override
  String get guest_checkin_photo_required => 'Photo required';

  @override
  String get guest_checkin_document_number_required =>
      'Document number is required';

  @override
  String get guest_checkin_confirm => 'Confirm';

  @override
  String guest_checkin_capture_error(String error) {
    return 'Error al capturar imagen: $error';
  }

  @override
  String get admin_chat_title => 'Chat';

  @override
  String get admin_chat_online => 'Online';

  @override
  String get chat_delete_message => 'Delete message';

  @override
  String get chat_delete_message_confirm_body =>
      'Are you sure you want to delete this message? This action cannot be undone.';

  @override
  String get chat_delete_message_error => 'Could not delete the message';

  @override
  String get admin_chat_delete_conversation => 'Delete conversation';

  @override
  String get admin_chat_delete_confirm_body =>
      'Are you sure you want to delete this conversation?';

  @override
  String get admin_chat_deleted_success => 'Conversation deleted successfully';

  @override
  String admin_chat_error_deleting(String error) {
    return 'Error deleting conversation: $error';
  }

  @override
  String get admin_checkin_detail_title => 'Check-in Detail';

  @override
  String get admin_checkin_validate => 'Validate';

  @override
  String get admin_checkin_reject => 'Reject';

  @override
  String get admin_checkin_cancel_booking => 'Cancel Booking';

  @override
  String get admin_checkin_error_loading => 'Error loading';

  @override
  String get admin_checkin_not_found => 'Check-in not found';

  @override
  String get admin_checkin_status_pending => 'Pending';

  @override
  String get admin_checkin_status_validated => 'Validated';

  @override
  String get admin_checkin_status_rejected => 'Rejected';

  @override
  String get admin_checkin_status_cancelled => 'Cancelled';

  @override
  String get admin_checkin_status_draft => 'Draft';

  @override
  String get admin_checkin_submitted_label => 'Submitted:';

  @override
  String get admin_checkin_validated_label => 'Validated:';

  @override
  String get admin_checkin_rejected_label => 'Rejected:';

  @override
  String get admin_checkin_cancelled_label => 'Cancelled:';

  @override
  String get admin_checkin_booking_info => 'Booking Info';

  @override
  String get admin_checkin_property_label => 'Property:';

  @override
  String get admin_checkin_units_label => 'rooms';

  @override
  String get admin_checkin_unit_label => 'room';

  @override
  String get admin_checkin_code_label => 'Code:';

  @override
  String get admin_checkin_checkin_date_label => 'Check-in:';

  @override
  String get admin_checkin_checkout_date_label => 'Check-out:';

  @override
  String get admin_checkin_guests_section => 'GUESTS';

  @override
  String get admin_checkin_primary_badge => 'Primary';

  @override
  String get admin_checkin_na => 'N/A';

  @override
  String get admin_checkin_documents_section => 'DOCUMENTS';

  @override
  String get admin_checkin_unknown_guest => 'Unknown guest';

  @override
  String get admin_checkin_signature_section => 'SIGNATURE';

  @override
  String get admin_checkin_doc_type_dni => 'DNI';

  @override
  String get admin_checkin_doc_type_nie => 'NIE';

  @override
  String get admin_checkin_doc_type_passport => 'Passport';

  @override
  String get admin_checkin_image_load_error => 'Error loading image';

  @override
  String get admin_checkin_validate_title => 'Validate Check-in';

  @override
  String get admin_checkin_validate_message =>
      'Are you sure you want to validate this check-in?';

  @override
  String get admin_checkin_validated_success =>
      'Check-in validated successfully';

  @override
  String admin_checkin_error(String error) {
    return 'Error: $error';
  }

  @override
  String get admin_checkin_reject_title => 'Reject Check-in';

  @override
  String get admin_checkin_reject_message =>
      'Are you sure you want to reject this check-in?';

  @override
  String get admin_checkin_reject_hint => 'Reason for rejection (optional)...';

  @override
  String get admin_checkin_no_reason => 'No reason';

  @override
  String get admin_checkin_rejected_success => 'Check-in rejected successfully';

  @override
  String get admin_checkin_cancel_message =>
      'Are you sure you want to cancel this booking?';

  @override
  String get admin_checkin_cancel_warning => 'This action cannot be undone.';

  @override
  String get admin_checkin_cancel_reason_label => 'Cancellation reason';

  @override
  String get admin_checkin_cancel_reason_hint =>
      'Describe the reason for cancellation...';

  @override
  String get admin_checkin_cancelled_success =>
      'Booking cancelled successfully';

  @override
  String get admin_invoice_generate_pdf => 'Generate PDF';

  @override
  String get admin_invoice_print => 'Print';

  @override
  String get admin_invoice_share => 'Share';

  @override
  String get admin_invoice_download => 'Download';

  @override
  String get admin_invoice_share_title => 'Share Invoice';

  @override
  String get admin_invoice_copy_link => 'Copy link';

  @override
  String admin_invoice_pdf_saved(String path) {
    return 'PDF saved to: $path';
  }

  @override
  String get admin_invoice_issue => 'Issue';

  @override
  String get admin_invoice_mark_paid => 'Mark as paid';

  @override
  String admin_invoice_paid_on(String date) {
    return 'Paid on $date';
  }

  @override
  String admin_invoice_cancelled(String reason) {
    return 'Cancelled: $reason';
  }

  @override
  String get admin_invoice_issue_confirm_title => 'Issue Invoice';

  @override
  String admin_invoice_issue_confirm_message(String invoiceNumber) {
    return 'Are you sure you want to issue invoice $invoiceNumber?';
  }

  @override
  String get admin_invoice_mark_paid_confirm_title => 'Mark as Paid';

  @override
  String admin_invoice_mark_paid_confirm_message(String total) {
    return 'Do you confirm that payment of $total has been received?';
  }

  @override
  String get admin_invoice_confirm_payment => 'Confirm payment';

  @override
  String get admin_invoice_cancel_confirm_title => 'Cancel Invoice';

  @override
  String get admin_invoice_cancel_reason_label => 'Cancellation reason';

  @override
  String get admin_invoice_cancel_reason_hint =>
      'Describe the reason for cancellation...';

  @override
  String get admin_invoice_dont_cancel => 'Don\'t cancel';

  @override
  String get admin_invoice_cancel_invoice => 'Cancel invoice';

  @override
  String admin_invoice_error_generate_pdf(String error) {
    return 'Error generating PDF: $error';
  }

  @override
  String admin_invoice_error_share(String error) {
    return 'Error sharing: $error';
  }

  @override
  String admin_invoice_error_download(String error) {
    return 'Error downloading: $error';
  }

  @override
  String get admin_invoice_nif_label => 'NIF/CIF:';

  @override
  String get admin_invoice_label => 'Invoice';

  @override
  String get admin_invoice_bill_to => 'Bill to';

  @override
  String get admin_invoice_issue_date_label => 'Issue date:';

  @override
  String get admin_invoice_due_date_label => 'Due date:';

  @override
  String get admin_invoice_period_label => 'Period';

  @override
  String get admin_invoice_booking_label => 'Booking';

  @override
  String get admin_invoice_no_line_items => 'No items';

  @override
  String get admin_invoice_col_description => 'Description';

  @override
  String get admin_invoice_col_qty => 'Qty';

  @override
  String get admin_invoice_col_price => 'Price';

  @override
  String get admin_invoice_col_total => 'Total';

  @override
  String get admin_invoice_tax_base => 'Tax base';

  @override
  String get admin_invoice_tax_label => 'VAT';

  @override
  String get admin_invoice_total_label => 'Total';

  @override
  String get admin_invoice_notes_label => 'Notes';

  @override
  String get admin_notifications_title => 'Notifications';

  @override
  String get admin_notifications_empty_title => 'No notifications';

  @override
  String get admin_notifications_empty_subtitle =>
      'Notifications will appear here';

  @override
  String get admin_notifications_mark_all_read => 'Mark all as read';

  @override
  String get admin_notifications_mark_read => 'Mark as read';

  @override
  String get admin_notifications_delete_all => 'Delete all';

  @override
  String get admin_notifications_delete_all_title => 'Delete all notifications';

  @override
  String get admin_notifications_delete_all_confirm =>
      'Are you sure you want to delete all notifications?';

  @override
  String admin_notifications_unread_count(int count) {
    return '$count unread';
  }

  @override
  String get guest_access_checkin => 'Check-in';

  @override
  String get guest_access_checkout => 'Check-out';

  @override
  String get guest_access_checkout_label => 'Checkout';

  @override
  String guest_access_checkout_until(String time) {
    return 'Until $time';
  }

  @override
  String get guest_access_checkout_deadline => 'Checkout deadline';

  @override
  String get guest_access_checkout_instructions => 'Checkout instructions';

  @override
  String get guest_access_code_label => 'Code';

  @override
  String guest_access_code_available_at(String date, String time) {
    return 'Available on $date at $time';
  }

  @override
  String get guest_access_code_provided_by_staff => 'Provided by staff';

  @override
  String get guest_access_locker_code => 'Locker code';

  @override
  String get guest_access_locker_code_label => 'Locker code';

  @override
  String guest_access_locker_available_at(String date) {
    return 'Available on $date';
  }

  @override
  String get guest_access_key_locker => 'Key locker';

  @override
  String get guest_access_door_code => 'Door code';

  @override
  String get guest_access_building_access => 'Building access';

  @override
  String get guest_access_building_instructions =>
      'Building access instructions';

  @override
  String get guest_access_apartment_access => 'Apartment access';

  @override
  String get guest_access_apartment_instructions =>
      'Apartment access instructions';

  @override
  String get guest_access_location => 'Location';

  @override
  String get guest_access_contact => 'Contact';

  @override
  String get guest_access_contact_description => 'Contact us if you need help';

  @override
  String guest_access_copied(String label) {
    return '$label copied to clipboard';
  }

  @override
  String get guest_access_open_maps => 'Open in Maps';

  @override
  String get guest_access_network => 'Network';

  @override
  String get guest_access_network_name => 'Network name';

  @override
  String get guest_access_password => 'Password';

  @override
  String get guest_access_company_name => 'BF Stay';

  @override
  String get guest_access_house_rules => 'House rules';

  @override
  String get guest_access_rules_warning =>
      'Please read the house rules before your arrival';

  @override
  String get guest_access_your_accommodation => 'Your accommodation';

  @override
  String get guest_access_your_codes => 'Your codes';

  @override
  String get guest_access_guest => 'Guest';

  @override
  String guest_access_welcome_message(String unitName) {
    return 'Welcome to $unitName';
  }

  @override
  String guest_access_hello(String name) {
    return 'Hello $name';
  }

  @override
  String guest_access_codes_available_datetime(String date, String time) {
    return 'Available on $date at $time';
  }

  @override
  String guest_access_codes_available_message(String time) {
    return 'Your code will be available from $time';
  }

  @override
  String get guest_access_loading_instructions => 'Loading instructions...';

  @override
  String get guest_access_cannot_load_instructions =>
      'Cannot load instructions';

  @override
  String get guest_access_rule_no_parties_title => 'No parties';

  @override
  String get guest_access_rule_no_parties_description =>
      'No parties or events allowed';

  @override
  String get guest_access_rule_no_smoking_title => 'No smoking';

  @override
  String get guest_access_rule_smoke_free_description =>
      'This is a smoke-free property';

  @override
  String get guest_access_rule_registered_only_title => 'Registered only';

  @override
  String get guest_access_rule_registered_only_description =>
      'Only registered guests can access';

  @override
  String get guest_accommodation_title => 'Accommodation';

  @override
  String get guest_accommodation_error_loading => 'Error loading';

  @override
  String get guest_accommodation_error_occurred => 'An error occurred';

  @override
  String get guest_accommodation_no_booking => 'Booking not found';

  @override
  String get guest_accommodation_booking_not_found => 'Booking not found';

  @override
  String get guest_accommodation_no_unit_info => 'No unit info available';

  @override
  String get guest_accommodation_address => 'Address';

  @override
  String get guest_accommodation_address_unavailable => 'Address unavailable';

  @override
  String get guest_accommodation_box_location => 'Box location';

  @override
  String get guest_accommodation_access_codes => 'Access codes';

  @override
  String get guest_accommodation_access_instructions => 'Access instructions';

  @override
  String get guest_accommodation_main_door => 'Main door';

  @override
  String get guest_accommodation_door_code => 'Door code';

  @override
  String get guest_accommodation_portal_code => 'Portal code';

  @override
  String get guest_accommodation_key_box_code => 'Key box code';

  @override
  String get guest_accommodation_keybox_description => 'Code for key box';

  @override
  String get guest_accommodation_wifi_password => 'WiFi password';

  @override
  String guest_accommodation_rooms_count(int count) {
    return '$count rooms';
  }

  @override
  String get guest_accommodation_hotel_rules => 'Hotel rules';

  @override
  String get guest_accommodation_apartment_rules => 'Apartment rules';

  @override
  String get guest_accommodation_rules_description =>
      'Check your accommodation rules';

  @override
  String guest_accommodation_rules_load_error(String error) {
    return 'Error loading rules: $error';
  }

  @override
  String guest_accommodation_codes_available_datetime(
    String date,
    String time,
  ) {
    return 'Available on $date at $time';
  }

  @override
  String guest_accommodation_codes_available_message(String time) {
    return 'Your codes will be available when your stay begins ($time)';
  }

  @override
  String guest_accommodation_file_not_found(String message) {
    return 'File not found: $message';
  }

  @override
  String get guest_accommodation_cannot_open_document => 'Cannot open document';

  @override
  String get guest_accommodation_tap_for_access_info => 'Tap for access info';

  @override
  String get guest_chat_default_title => 'Chat';

  @override
  String get guest_chat_online => 'Online';

  @override
  String get guest_chat_start_conversation => 'Start conversation';

  @override
  String get guest_chat_welcome_message => 'Hello! How can we help you?';

  @override
  String get guest_checkin_label => 'Check-in';

  @override
  String get guest_checkin_back => 'Back';

  @override
  String get guest_checkin_continue => 'Continue';

  @override
  String get guest_checkin_complete => 'Complete';

  @override
  String get guest_checkin_loading_booking => 'Loading booking data...';

  @override
  String get guest_checkin_error_loading => 'Error loading';

  @override
  String get guest_checkin_booking => 'Booking';

  @override
  String get guest_checkin_code => 'Code';

  @override
  String get guest_checkin_guests_label => 'Guests';

  @override
  String guest_checkin_guests_count(int count) {
    return '$count guests';
  }

  @override
  String guest_checkin_guests_registered(int count) {
    return '$count registered';
  }

  @override
  String guest_checkin_guests_summary(int count) {
    return '$count guests';
  }

  @override
  String get guest_checkin_guest_data => 'Guest data';

  @override
  String get guest_checkin_guest_data_description =>
      'Complete the data for all guests';

  @override
  String get guest_checkin_holder_badge => 'PRIMARY';

  @override
  String get guest_checkin_holder_signature => 'Primary guest signature';

  @override
  String get guest_checkin_no_name => 'No name';

  @override
  String get guest_checkin_guest_no_name => 'Guest without name';

  @override
  String guest_checkin_adults_children(int adults, int children) {
    return '$adults adults and $children minors';
  }

  @override
  String get guest_checkin_minor_badge => 'MINOR';

  @override
  String guest_checkin_young_document_required(int age) {
    return 'Under $age, document required';
  }

  @override
  String get guest_checkin_document_required => 'Document required';

  @override
  String get guest_checkin_upload => 'Upload';

  @override
  String guest_checkin_documents_uploaded(int completed, int total) {
    return '$completed of $total documents uploaded';
  }

  @override
  String get guest_checkin_all_documents_uploaded => 'All documents uploaded';

  @override
  String get guest_checkin_upload_documents_description =>
      'Upload photos of identity documents for all guests';

  @override
  String get guest_checkin_uploaded_documents => 'Uploaded documents';

  @override
  String get guest_checkin_pending_documents => 'Pending documents';

  @override
  String get guest_checkin_identity_documents => 'Identity documents';

  @override
  String get guest_checkin_signature_description =>
      'Signature of the booking primary guest';

  @override
  String get guest_checkin_signature_pending => 'Signature pending';

  @override
  String get guest_checkin_signature_captured => 'Signature captured';

  @override
  String get guest_checkin_signature_captured_short => 'Signature';

  @override
  String get guest_checkin_clear_signature => 'Clear signature';

  @override
  String get guest_checkin_step_guests => 'Guests';

  @override
  String get guest_checkin_step_documents => 'Documents';

  @override
  String get guest_checkin_step_signature => 'Signature';

  @override
  String get guest_checkin_step_confirm => 'Confirm';

  @override
  String get guest_checkin_online => 'Online';

  @override
  String get guest_checkin_pending => 'Pending';

  @override
  String get guest_checkin_validated => 'Validated';

  @override
  String get guest_checkin_waiting_validation => 'Waiting validation';

  @override
  String get guest_checkin_completed => 'Completed';

  @override
  String get guest_checkin_completed_success =>
      'Check-in completed successfully';

  @override
  String get guest_checkin_sending => 'Sending...';

  @override
  String get guest_checkin_progress => 'Check-in progress';

  @override
  String get guest_checkin_confirmation => 'Check-in Confirmation';

  @override
  String get guest_checkin_confirmation_description =>
      'Your check-in has been sent. Now you need to wait for the accommodation to validate it.';

  @override
  String get guest_checkin_legal_notice => 'Legal notice';

  @override
  String get guest_checkout_title => 'Check-out';

  @override
  String get guest_checkout_label => 'Checkout';

  @override
  String get guest_checkout_checkin_label => 'Check-in';

  @override
  String get guest_checkout_checkout_label => 'Check-out';

  @override
  String guest_checkout_nights_count(int count) {
    return '$count nights';
  }

  @override
  String guest_checkout_guests_count(int count) {
    return '$count guests';
  }

  @override
  String get guest_checkout_stay_summary => 'Stay summary';

  @override
  String get guest_checkout_confirm => 'Confirm';

  @override
  String get guest_checkout_confirm_button => 'Confirm checkout';

  @override
  String get guest_checkout_confirm_dialog_title => 'Confirm checkout?';

  @override
  String get guest_checkout_confirm_dialog_message =>
      'You are about to confirm your checkout. Do you want to continue?';

  @override
  String get guest_checkout_confirm_info => 'Confirming checkout...';

  @override
  String get guest_checkout_processing => 'Processing...';

  @override
  String get guest_checkout_completed => 'Checkout completed';

  @override
  String get guest_checkout_thank_you => 'Thank you for your stay!';

  @override
  String get guest_checkout_feedback_title => 'Your opinion matters';

  @override
  String get guest_checkout_feedback_hint => 'Tell us about your experience...';

  @override
  String get guest_checkout_rating_title => 'Rate your stay';

  @override
  String get guest_checkout_review_description =>
      'Your opinion helps other travelers';

  @override
  String get guest_checkout_loading => 'Loading...';

  @override
  String get guest_checkout_error_loading => 'Error loading';

  @override
  String get guest_checkout_already_done => 'Checkout already done';

  @override
  String get guest_checkout_already_done_message =>
      'You have already checked out. Thank you!';

  @override
  String get guest_home_welcome => 'Welcome';

  @override
  String get guest_home_welcome_stay => 'Welcome to your stay';

  @override
  String guest_home_hello_name(String name) {
    return 'Hello, $name';
  }

  @override
  String get guest_home_your_stay => 'Your Stay';

  @override
  String get guest_home_no_booking => 'No bookings';

  @override
  String get guest_home_not_authenticated => 'Not authenticated';

  @override
  String get guest_home_stay_active_enjoy => 'Your stay is active. Enjoy!';

  @override
  String get guest_home_quick_actions => 'Quick actions';

  @override
  String get guest_home_checkin => 'Check-in';

  @override
  String get guest_home_checkout => 'Check-out';

  @override
  String get guest_home_chat => 'Chat';

  @override
  String get guest_home_guide => 'Guide';

  @override
  String get guest_home_rules => 'Rules';

  @override
  String get guest_home_parkings => 'Parking';

  @override
  String get guest_home_accommodations => 'Accommodations';

  @override
  String get guest_home_accommodation => 'Accommodation';

  @override
  String guest_home_rooms_count(int count) {
    return '$count rooms';
  }

  @override
  String get guest_home_guests => 'Guests';

  @override
  String guest_home_nights(int count) {
    return '$count nights';
  }

  @override
  String get guest_home_what_to_see => 'What to see';

  @override
  String get guest_home_instructions => 'Instructions';

  @override
  String get guest_home_my_accommodation => 'My accommodation';

  @override
  String get guest_home_booking_cancelled => 'Booking cancelled';

  @override
  String get guest_home_booking_cancelled_message =>
      'Your booking has been cancelled. Contact reception.';

  @override
  String get guest_home_cancellation_reason => 'Cancellation reason';

  @override
  String get guest_home_checkin_pending => 'Check-in pending';

  @override
  String get guest_home_checkin_sent_waiting =>
      'Check-in sent, waiting validation';

  @override
  String get guest_home_checkin_rejected => 'Check-in rejected';

  @override
  String get guest_home_rejection_reason => 'Rejection reason';

  @override
  String get guest_home_pending_validation => 'Pending validation';

  @override
  String get guest_home_complete_checkin_access =>
      'Complete check-in to access';

  @override
  String get guest_home_contact_reception => 'Contact reception';

  @override
  String get guest_home_correct_errors_resend => 'Correct errors and resend';

  @override
  String get guest_home_physical_registration => 'In-person registration';

  @override
  String get guest_home_romantic_pack => 'Romantic Pack';

  @override
  String guest_jacuzzi_note(String note) {
    return 'Note: $note';
  }

  @override
  String get public_services_title => 'Our Services';

  @override
  String get public_service_rules_title => 'House Rules';

  @override
  String get public_service_rules_desc => 'Rules and recommendations.';

  @override
  String public_copyright(int year) {
    return '© $year BF Stay • All rights reserved';
  }

  @override
  String get public_access_booking => 'Access My Booking';

  @override
  String staff_dashboard_greeting(String name) {
    return 'Hello $name';
  }

  @override
  String get staff_dashboard_control_panel => 'Control Panel';

  @override
  String get staff_dashboard_daily_summary => 'Daily Summary';

  @override
  String get staff_dashboard_occupancy => 'Occupancy';

  @override
  String get staff_dashboard_pending => 'Pending';

  @override
  String get staff_dashboard_pending_checkin => 'Pending check-ins';

  @override
  String get staff_dashboard_pending_checkout => 'Pending check-outs';

  @override
  String get staff_dashboard_pending_tasks => 'Pending tasks';

  @override
  String get staff_dashboard_checkins_today => 'Check-ins today';

  @override
  String get staff_dashboard_checkouts_today => 'Check-outs today';

  @override
  String get staff_dashboard_quick_actions => 'Quick actions';

  @override
  String get staff_dashboard_manage_checkins => 'Manage check-ins';

  @override
  String get staff_dashboard_view_guests => 'View guests';

  @override
  String staff_dashboard_room_extras(String room) {
    return 'Room $room - Extras';
  }

  @override
  String get staff_dashboard_cleaning_request => 'Cleaning request';

  @override
  String staff_dashboard_room_guest(String room, String guest) {
    return 'Room $room - $guest';
  }

  @override
  String get staff_dashboard_generate_report => 'Generate report';

  @override
  String get staff_checkins_title => 'Check-ins';

  @override
  String get staff_checkins_tab_pending => 'Pending';

  @override
  String get staff_checkins_tab_in_progress => 'In Progress';

  @override
  String get staff_checkins_tab_completed => 'Completed';

  @override
  String get staff_checkins_status_pending => 'Pending';

  @override
  String get staff_checkins_status_in_progress => 'In Progress';

  @override
  String get staff_checkins_status_completed => 'Completed';

  @override
  String get staff_checkins_start => 'Start';

  @override
  String get staff_checkins_new_checkin => 'New check-in';

  @override
  String get staff_checkins_complete => 'Complete';

  @override
  String get staff_checkins_view_details => 'View details';

  @override
  String get guest_access_wifi_password_label => 'WiFi Password';

  @override
  String get guest_access_locker_provided_by_staff => 'Provided by staff';

  @override
  String get guest_access_rule_smoke_free_title => 'No smoking';

  @override
  String get guest_accommodation_view_rules_pdf => 'View rules as PDF';

  @override
  String get public_hero_title_line1 => 'Your Stay,';

  @override
  String get public_hero_title_line2 => 'Elevated';

  @override
  String get admin_booking_send_whatsapp_title => 'Send code via WhatsApp';

  @override
  String get admin_booking_send_whatsapp_no_phone =>
      'Guest has no phone number';

  @override
  String get admin_booking_send_whatsapp_no_phone_desc =>
      'Enter a phone number to send the code via WhatsApp.';

  @override
  String get admin_booking_send_whatsapp_phone_hint => '+44 700 000 000';

  @override
  String get admin_booking_send_whatsapp_error => 'Could not open WhatsApp';

  @override
  String admin_booking_send_whatsapp_message(
    String propertyName,
    String bookingCode,
    String checkIn,
    String checkOut,
  ) {
    return '🏠 *$propertyName*\n📋 Booking: *$bookingCode*\n📅 Check-in: $checkIn\n📅 Check-out: $checkOut\n\nDownload the BF Stay app to manage your stay.';
  }

  @override
  String get admin_checkin_more_actions => 'More actions';

  @override
  String get admin_checkin_danger_title => 'Delete data';

  @override
  String get admin_checkin_delete_title => 'Delete check-in';

  @override
  String get admin_checkin_delete_subtitle =>
      'Removes guests, documents and signature. The booking is kept and the guest can redo the check-in.';

  @override
  String get admin_checkin_delete_confirm_body =>
      'The registered guests, their documents and the signature will be deleted. The booking is kept and the guest will be able to complete the check-in again with the same code. No notice will be sent to them.';

  @override
  String get admin_checkin_deleted_success =>
      'Check-in deleted. The booking is pending check-in again.';

  @override
  String get admin_checkin_delete_booking_title =>
      'Delete check-in and booking';

  @override
  String get admin_checkin_delete_booking_subtitle =>
      'Removes the entire booking and all of its data. This cannot be undone.';

  @override
  String get admin_checkin_delete_booking_confirm_body =>
      'The entire booking will be deleted: check-in, guests, documents, invoices, payments and conversations. This action cannot be undone.';

  @override
  String admin_checkin_delete_booking_code_hint(String code) {
    return 'Type $code to confirm';
  }

  @override
  String get admin_checkin_booking_deleted_success =>
      'Booking deleted successfully';

  @override
  String get chat_attach_title => 'Attach';

  @override
  String get chat_attach_camera => 'Camera';

  @override
  String get chat_attach_gallery => 'Gallery';

  @override
  String get chat_attach_document => 'Document';

  @override
  String get chat_attachment_uploading => 'Sending file…';

  @override
  String get chat_attachment_too_large => 'The file exceeds the 10 MB limit';

  @override
  String get chat_attachment_error => 'The file could not be sent';

  @override
  String get chat_attachment_open_error => 'The file could not be opened';

  @override
  String chat_attachment_uploading_progress(int current, int total) {
    return 'Sending $current of $total…';
  }

  @override
  String get chat_attachment_save => 'Save to gallery';

  @override
  String get chat_attachment_saved => 'Image saved to the gallery';

  @override
  String get chat_attachment_save_error => 'The image could not be saved';

  @override
  String get admin_chat_search_hint => 'Search by name or booking code';

  @override
  String admin_chat_search_no_results(String query) {
    return 'No results for “$query”';
  }

  @override
  String admin_chat_archive_showing_recent(int days) {
    return 'Last $days days';
  }

  @override
  String get admin_chat_archive_showing_all => 'All, including archived';

  @override
  String get admin_chat_archive_show => 'Show archived';

  @override
  String get admin_chat_archive_hide => 'Hide archived';

  @override
  String get admin_deposit_section => 'DEPOSIT';

  @override
  String get admin_deposit_status_none => 'No deposit';

  @override
  String get admin_deposit_status_pending => 'Awaiting payment';

  @override
  String get admin_deposit_status_paid => 'Paid';

  @override
  String get admin_deposit_status_returned => 'Returned';

  @override
  String get admin_deposit_none_hint =>
      'This booking is validated without a deposit. To block access until the guest pays, request a deposit.';

  @override
  String get admin_deposit_blocking_hint =>
      'The guest will not see the access codes until you mark the deposit as paid.';

  @override
  String get admin_deposit_request_button => 'Request deposit';

  @override
  String get admin_deposit_resend_button => 'Resend link';

  @override
  String get admin_deposit_waive_button => 'Waive';

  @override
  String get admin_deposit_confirm_button => 'Mark paid and validate';

  @override
  String get admin_deposit_mark_paid_button => 'Mark as paid';

  @override
  String get admin_deposit_return_button => 'Register return';

  @override
  String get admin_deposit_open_link => 'Open link';

  @override
  String admin_deposit_requested_info(String date, String channels) {
    return 'Sent on $date via $channels';
  }

  @override
  String admin_deposit_requested_info_no_channel(String date) {
    return 'Requested on $date';
  }

  @override
  String admin_deposit_paid_info(String date) {
    return 'Paid on $date';
  }

  @override
  String admin_deposit_reference_info(String reference) {
    return 'Ref. $reference';
  }

  @override
  String admin_deposit_returned_info(
    String date,
    String returned,
    String retained,
  ) {
    return 'Returned on $date: $returned · Retained: $retained';
  }

  @override
  String admin_deposit_retained_reason_info(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get admin_deposit_channel_chat => 'App chat';

  @override
  String get admin_deposit_channel_whatsapp => 'WhatsApp';

  @override
  String get admin_deposit_channel_email => 'Email';

  @override
  String get admin_deposit_channel_none => 'Chat only';

  @override
  String get admin_deposit_request_title => 'Request deposit';

  @override
  String get admin_deposit_amount_label => 'Amount (€)';

  @override
  String get admin_deposit_link_label => 'Payment link';

  @override
  String get admin_deposit_link_hint => 'Paste your payment gateway link';

  @override
  String get admin_deposit_send_via => 'Send via';

  @override
  String get admin_deposit_also_send_via => 'Also send via';

  @override
  String admin_deposit_save_default(String property) {
    return 'Save as suggested amount for $property';
  }

  @override
  String get admin_deposit_send_button => 'Send link';

  @override
  String get admin_deposit_amount_invalid => 'Enter a valid amount';

  @override
  String get admin_deposit_link_invalid => 'The link must start with https://';

  @override
  String get admin_deposit_no_phone => 'No phone';

  @override
  String get admin_deposit_no_email => 'No email';

  @override
  String get admin_deposit_no_app_user =>
      'The guest has not opened the app yet';

  @override
  String get admin_deposit_no_channel => 'Choose at least one channel';

  @override
  String admin_deposit_guest_message(String name, String amount, String link) {
    return 'Hi $name, to complete your check-in please pay the $amount deposit using this secure payment link:\n$link\n\nAs soon as we receive it we will validate your check-in and you will have access to all the information about your stay. Thank you!';
  }

  @override
  String get admin_deposit_confirm_title => 'Confirm deposit payment';

  @override
  String admin_deposit_confirm_message_validate(String amount) {
    return 'Have you checked in your payment gateway that $amount has been received? Confirming will validate the check-in and give the guest access.';
  }

  @override
  String admin_deposit_confirm_message_paid_only(String amount) {
    return 'Have you checked in your payment gateway that $amount has been received? The guest has not submitted the check-in yet: it will be validated normally once submitted.';
  }

  @override
  String get admin_deposit_reference_label =>
      'Transaction reference (optional)';

  @override
  String get admin_deposit_confirm_action => 'Confirm payment';

  @override
  String get admin_deposit_waive_title => 'Waive deposit';

  @override
  String get admin_deposit_waive_message =>
      'The booking will go back to normal validation and the guest will not have to pay the deposit. Continue?';

  @override
  String get admin_deposit_return_title => 'Register return';

  @override
  String admin_deposit_return_total(String amount) {
    return 'Deposit collected: $amount';
  }

  @override
  String get admin_deposit_returned_label => 'Amount returned (€)';

  @override
  String admin_deposit_retained_preview(String amount) {
    return '$amount will be retained';
  }

  @override
  String get admin_deposit_reason_label => 'Reason for retention';

  @override
  String get admin_deposit_reason_required => 'Enter the reason';

  @override
  String get admin_deposit_returned_exceeds =>
      'Cannot exceed the deposit collected';

  @override
  String get admin_deposit_save => 'Save';

  @override
  String get admin_deposit_done_title => 'Done';

  @override
  String get admin_deposit_requested_success =>
      'Deposit requested. The guest will not have access until you mark it as paid.';

  @override
  String get admin_deposit_confirmed_validated =>
      'Deposit paid and check-in validated. The guest now has access.';

  @override
  String get admin_deposit_confirmed_only =>
      'Deposit marked as paid. The check-in will be validated normally once the guest submits it.';

  @override
  String get admin_deposit_waived_success =>
      'Deposit waived. The booking is back to normal validation.';

  @override
  String get admin_deposit_returned_success => 'Return registered.';

  @override
  String get admin_deposit_error_title => 'Could not complete';

  @override
  String admin_deposit_send_failed(String channel) {
    return 'The deposit was registered, but it could not be sent via $channel. We copied the message with the link: paste it wherever you like to send it to the guest.';
  }

  @override
  String get admin_deposit_validate_blocked =>
      'This booking has a pending deposit. Use \"Mark paid and validate\" once you have checked the payment, or waive it.';

  @override
  String get guest_home_deposit_pending =>
      'Waiting for the deposit payment. Please check the link we sent you.';

  @override
  String get guest_checkin_privacy_title => 'Your documents are protected';

  @override
  String get guest_checkin_privacy_purpose =>
      'We only use them for the traveller registration required by Spanish law (RD 933/2021).';

  @override
  String get guest_checkin_privacy_watermark =>
      'A «COPIA» (copy) watermark is added so they cannot be used for anything else.';

  @override
  String get guest_checkin_privacy_deletion =>
      'They are permanently deleted 24 hours after your check-in is validated, or if the booking is cancelled.';

  @override
  String get guest_checkin_privacy_photo_tips =>
      'Take the photo on a flat surface, without glare and with all the details legible.';

  @override
  String get admin_docs_privacy_title => 'Document privacy';

  @override
  String admin_docs_privacy_scheduled(String date) {
    return 'Images will be deleted automatically on $date';
  }

  @override
  String get admin_docs_privacy_scheduled_now =>
      'Images will be deleted in the next run (max. 15 min)';

  @override
  String get admin_docs_privacy_reason_validated =>
      '24 h after the check-in was validated';

  @override
  String get admin_docs_privacy_reason_cancelled => 'Booking cancelled';

  @override
  String get admin_docs_privacy_reason_checkout =>
      'Check-in not validated: deleted after check-out';

  @override
  String get admin_docs_privacy_reason_after_checkout =>
      'Deleted the day after check-out';

  @override
  String get admin_docs_privacy_reason_manual => 'Deleted manually';

  @override
  String get admin_docs_privacy_retained =>
      'Retained: they will not be deleted until you release them';

  @override
  String admin_docs_privacy_retained_by(String name, String date) {
    return '$name · $date';
  }

  @override
  String admin_docs_privacy_deleted(String date) {
    return 'Images deleted on $date under the privacy policy';
  }

  @override
  String get admin_docs_privacy_data_kept =>
      'Guest details (name, document, nationality…) are kept.';

  @override
  String get admin_docs_privacy_retain_button => 'Retain';

  @override
  String get admin_docs_privacy_release_button => 'Release';

  @override
  String get admin_docs_privacy_delete_button => 'Delete now';

  @override
  String get admin_docs_privacy_retain_dialog_title => 'Retain documents';

  @override
  String get admin_docs_privacy_retain_dialog_body =>
      'Automatic deletion will be paused until you release them. Use it only if there is an incident (damage, complaint, police request).';

  @override
  String get admin_docs_privacy_retain_reason_hint =>
      'Reason (required, at least 5 characters)';

  @override
  String get admin_docs_privacy_delete_dialog_title => 'Delete the images now?';

  @override
  String admin_docs_privacy_delete_dialog_body(int count) {
    return 'The $count document images of this booking will be permanently deleted. This cannot be undone.';
  }

  @override
  String get admin_docs_privacy_delete_confirm => 'Delete permanently';

  @override
  String get admin_docs_privacy_retained_success => 'Documents retained';

  @override
  String get admin_docs_privacy_released_success => 'Retention released';

  @override
  String get admin_docs_privacy_deleted_success => 'Images deleted';

  @override
  String get admin_docs_privacy_error_title =>
      'The action could not be completed';

  @override
  String admin_docs_image_deleted(String date) {
    return 'Image deleted on $date';
  }
}
