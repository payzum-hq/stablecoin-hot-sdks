import { test } from 'node:test'
import assert from 'node:assert/strict'
import { StablecoinHotError, SubmitClient } from './index.js'

test('submits with bearer token and returns redirect/submission id', async () => {
  let seen
  const fakeFetch = async (url, init) => {
    seen = { url, init }
    return new Response(JSON.stringify({ redirect: '/directory/submit/thanks/', submission_id: 'sub_1' }), { status: 200 })
  }
  const client = new SubmitClient({ token: 'sh_dir_test', fetch: fakeFetch })
  const result = await client.submit({ name: 'Acme', tagline: 'x', website: 'https://acme.test', categories: ['payments'], contact_email: 'a@acme.test' })
  assert.deepEqual(result, { redirect: '/directory/submit/thanks/', submissionId: 'sub_1' })
  assert.equal(seen.url, 'https://stablecoin.hot/api/v1/submit')
  assert.equal(seen.init.headers.authorization, 'Bearer sh_dir_test')
  assert.equal(JSON.parse(seen.init.body).name, 'Acme')
})

test('maps API errors and rate limits', async () => {
  const fakeFetch = async () => new Response(JSON.stringify({ error: 'rate_limited' }), { status: 429 })
  const client = new SubmitClient('sh_dir_test', { fetch: fakeFetch })
  await assert.rejects(
    () => client.submit({}),
    (err) => err instanceof StablecoinHotError && err.status === 429 && err.code === 'rate_limited',
  )
})

test('requires a token and maps network errors', async () => {
  assert.throws(() => new SubmitClient(''), (err) => err instanceof StablecoinHotError && err.code === 'missing_token')
  const client = new SubmitClient('sh_dir_test', { fetch: async () => { throw new Error('offline') } })
  await assert.rejects(() => client.submit({}), (err) => err instanceof StablecoinHotError && err.code === 'network_error')
})

test('falls back to the default timeout for non-positive values', () => {
  const client = new SubmitClient('sh_dir_test', { timeoutMs: -5, fetch: async () => new Response('{}') })
  assert.equal(client.timeoutMs, 15_000)
})
