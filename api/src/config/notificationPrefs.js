// Which notification types a driver can switch off, and the column that stores each choice.
// Types that are not listed here (none today) are always sent.
const TYPE_TO_COLUMN = {
  session_started: 'notify_session_started',
  session_expiring: 'notify_session_expiring',
  session_expired: 'notify_session_expired',
  summons: 'notify_summons',
  weather_alert: 'notify_weather'
};

// API name -> column, for the settings endpoints
const SETTING_TO_COLUMN = {
  session_started: 'notify_session_started',
  session_expiring: 'notify_session_expiring',
  session_expired: 'notify_session_expired',
  summons: 'notify_summons',
  weather: 'notify_weather'
};

const WARN_MINUTE_CHOICES = [5, 10, 15];

module.exports = { TYPE_TO_COLUMN, SETTING_TO_COLUMN, WARN_MINUTE_CHOICES };
