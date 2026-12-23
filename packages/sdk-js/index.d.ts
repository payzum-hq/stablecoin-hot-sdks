export interface SubmissionPayload {
  name: string
  tagline: string
  website: string
  categories: readonly string[]
  contact_email: string
  chains?: readonly string[]
  stablecoins?: readonly string[]
  country?: string | null
  geo_focus?: readonly string[]
  twitter?: string | null
  github?: string | null
  docs?: string | null
  tier_requested?: 'free' | 'featured' | 'featured-home' | 'featured-category' | 'featured-subcategory'
  billing_period?: 'monthly' | 'annual'
  payment_provider?: 'stripe' | 'payzum' | null
  featured_scope_slug?: string | null
}

export interface SubmitOptions {
  token: string
  baseUrl?: string
  timeoutMs?: number
  fetch?: typeof fetch
}

export interface SubmitResult {
  redirect: string
  submissionId: string
}

export declare class StablecoinHotError extends Error {
  readonly status: number
  readonly code: string
  readonly issues: readonly unknown[]
  readonly body: unknown
  constructor(message: string, info?: { status?: number; code?: string; issues?: readonly unknown[]; body?: unknown })
}

export declare class SubmitClient {
  constructor(token: string, options?: Omit<SubmitOptions, 'token'>)
  constructor(options: SubmitOptions)
  readonly baseUrl: string
  readonly timeoutMs: number
  submit(payload: SubmissionPayload): Promise<SubmitResult>
}

export default SubmitClient
