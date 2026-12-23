<?php

declare(strict_types=1);

namespace StablecoinHot\Submit;

use JsonException;

final class SubmitClient
{
    public const DEFAULT_BASE_URL = 'https://stablecoin.hot';
    private const USER_AGENT = 'stablecoin-hot-submit-php/0.1.0';

    /** @var callable(string, array<int, string>, string, int): array{status:int, body:string}|null */
    private $transport;

    public function __construct(
        private readonly string $token,
        private readonly string $baseUrl = self::DEFAULT_BASE_URL,
        private readonly int $timeoutSeconds = 15,
        ?callable $transport = null,
    ) {
        if (trim($token) === '') {
            throw new StablecoinHotException('A stablecoin.hot API token is required.', 0, 'missing_token');
        }
        if ($timeoutSeconds <= 0) {
            throw new StablecoinHotException('timeoutSeconds must be positive.', 0, 'invalid_options');
        }
        $this->transport = $transport;
    }

    /** @param array<string, mixed> $payload */
    public function submit(array $payload): SubmitResult
    {
        try {
            $body = json_encode($payload, JSON_THROW_ON_ERROR);
        } catch (JsonException $e) {
            throw new StablecoinHotException('Could not encode payload: ' . $e->getMessage(), 0, 'invalid_payload');
        }
        $url = rtrim($this->baseUrl, '/') . '/api/v1/submit';
        $headers = [
            'Authorization: Bearer ' . trim($this->token),
            'Content-Type: application/json',
            'Accept: application/json',
            'User-Agent: ' . self::USER_AGENT,
        ];
        $response = $this->transport !== null
            ? ($this->transport)($url, $headers, $body, $this->timeoutSeconds)
            : $this->curlTransport($url, $headers, $body, $this->timeoutSeconds);
        $status = $response['status'];
        $raw = $response['body'];
        try {
            $decoded = $raw === '' ? [] : json_decode($raw, true, 512, JSON_THROW_ON_ERROR);
        } catch (JsonException) {
            $decoded = [];
        }
        if (!is_array($decoded)) {
            $decoded = [];
        }
        if ($status < 200 || $status >= 300) {
            $code = is_string($decoded['error'] ?? null) && $decoded['error'] !== ''
                ? $decoded['error']
                : "http_{$status}";
            throw new StablecoinHotException("Submission failed: {$code}", $status, $code, $raw);
        }
        if (!is_string($decoded['redirect'] ?? null) || $decoded['redirect'] === '') {
            throw new StablecoinHotException('Unexpected response from the submit API.', $status, 'invalid_response', $raw);
        }
        return new SubmitResult(
            $decoded['redirect'],
            is_string($decoded['submission_id'] ?? null) ? $decoded['submission_id'] : '',
        );
    }

    /**
     * @param array<int, string> $headers
     * @return array{status:int, body:string}
     */
    private function curlTransport(string $url, array $headers, string $body, int $timeout): array
    {
        $curl = curl_init($url);
        if ($curl === false) {
            throw new StablecoinHotException('Could not initialize cURL.', 0, 'network_error');
        }
        curl_setopt_array($curl, [
            CURLOPT_POST => true,
            CURLOPT_POSTFIELDS => $body,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => $timeout,
            CURLOPT_CONNECTTIMEOUT => $timeout,
        ]);
        $result = curl_exec($curl);
        $status = (int) curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
        $error = curl_error($curl);
        curl_close($curl);
        if ($result === false) {
            throw new StablecoinHotException('Could not reach stablecoin.hot: ' . $error, 0, 'network_error');
        }
        return ['status' => $status, 'body' => (string) $result];
    }
}
