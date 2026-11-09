class HttpError extends Error {
  // `expose` lets a deliberate, safe 5xx message (e.g. "Weather is not available")
  // reach the client; other 5xx errors stay generic.
  constructor(status, message, { expose = false } = {}) {
    super(message);
    this.status = status;
    this.expose = expose;
  }
}
module.exports = HttpError;