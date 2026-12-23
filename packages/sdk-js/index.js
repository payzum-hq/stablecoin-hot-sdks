const DEFAULT_BASE_URL = 'https://stablecoin.hot'
const USER_AGENT = 'stablecoin-hot-submit-js/0.1.0'

export class StablecoinHotError extends Error {
  constructor(message, { status = 0, code = 'request_failed', issues = [], body = null } = {}) {
    super(message)
    this.name = 'StablecoinHotError'
    this.status = status
    this.code = code
    this.issues = issues
    this.body = body
  }
}

export class SubmitClient {
  /**
   * @param {string | { token: string, baseUrl?: string, timeoutMs?: number, fetch?: typeof fetch }} tokenOrOptions
   * @param {{ baseUrl?: string, timeoutMs?: number, fetch?: typeof fetch }} [options]
   */
  constructor(tokenOrOptions, options = {}) {
    if (typeof tokenOrOptions === 'string') {
      options = { ...options, token: tokenOrOptions }
    } else if (tokenOrOptions && typeof tokenOrOptions === 'object') {
      options = { ...options, ...tokenOrOptions }
    }
    this.token = typeof options.token === 'string' ? options.token.trim() : ''
    this.baseUrl = String(options.baseUrl ?? DEFAULT_BASE_URL).replace(/\/+$/, '')
    this.timeoutMs = Number.isFinite(options.timeoutMs) && options.timeoutMs > 0 ? options.timeoutMs : 15_000
    this.fetchImpl = options.fetch ?? globalThis.fetch
    if (!this.token) throw new StablecoinHotError('A stablecoin.hot API token is required.', { code: 'missing_token' })
    if (typeof this.fetchImpl !== 'function') {
      throw new StablecoinHotError('No fetch implementation available in this runtime.', { code: 'no_fetch' })
    }
  }

  /**
   * Submit a listing to POST /api/v1/submit.
   * @param {object} payload
   * @returns {Promise<{ redirect: string, submissionId: string }>}
   */
  async submit(payload) {
    if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
      throw new StablecoinHotError('Submission payload must be a JSON object.', { code: 'invalid_payload' })
    }
    const controller = new AbortController()
    const timer = setTimeout(() => controller.abort(), this.timeoutMs)
    let res
    try {
      res = await this.fetchImpl(`${this.baseUrl}/api/v1/submit`, {
        method: 'POST',
        signal: controller.signal,
        headers: {
          authorization: `Bearer ${this.token}`,
          'content-type': 'application/json',
          accept: 'application/json',
          'user-agent': USER_AGENT,
        },
        body: JSON.stringify(payload),
      })
    } catch (err) {
      const aborted = err && err.name === 'AbortError'
      throw new StablecoinHotError(aborted ? 'Request timed out.' : 'Could not reach stablecoin.hot.', {
        code: aborted ? 'timeout' : 'network_error',
      })
    } finally {
      clearTimeout(timer)
    }

    const text = await res.text().catch(() => '')
    let body = null
    if (text.length > 0) {
      try {
        body = JSON.parse(text)
      } catch {
        body = null
      }
    }
    if (!res.ok) {
      const code = body && typeof body.error === 'string' ? body.error : `http_${res.status}`
      const issues = body && Array.isArray(body.issues) ? body.issues : []
      throw new StablecoinHotError(`Submission failed: ${code}`, {
        status: res.status,
        code,
        issues,
        body,
      })
    }
    if (!body || typeof body.redirect !== 'string') {
      throw new StablecoinHotError('Unexpected response from the submit API.', {
        status: res.status,
        code: 'invalid_response',
        body,
      })
    }
    return {
      redirect: body.redirect,
      submissionId: typeof body.submission_id === 'string' ? body.submission_id : '',
    }
  }
}

export default SubmitClient
