<?php

declare(strict_types=1);

require __DIR__ . '/src/SubmitResult.php';
require __DIR__ . '/src/StablecoinHotException.php';
require __DIR__ . '/src/SubmitClient.php';

use StablecoinHot\Submit\StablecoinHotException;
use StablecoinHot\Submit\SubmitClient;

$seen = [];
$client = new SubmitClient('sh_dir_test', 'https://stablecoin.hot', 15, function (string $url, array $headers, string $body) use (&$seen): array {
    $seen = ['url' => $url, 'headers' => $headers, 'body' => $body];
    return ['status' => 200, 'body' => json_encode(['redirect' => '/directory/submit/thanks/', 'submission_id' => 'sub_1'])];
});
$result = $client->submit(['name' => 'Acme', 'tagline' => 'x', 'website' => 'https://acme.test', 'categories' => ['payments'], 'contact_email' => 'a@acme.test']);
if ($result->redirect !== '/directory/submit/thanks/' || $result->submissionId !== 'sub_1') throw new RuntimeException('unexpected result');
if ($seen['url'] !== 'https://stablecoin.hot/api/v1/submit') throw new RuntimeException('bad url');
if ($seen['headers'][0] !== 'Authorization: Bearer sh_dir_test') throw new RuntimeException('bad auth');
if (!str_contains($seen['body'], '"name":"Acme"')) throw new RuntimeException('bad body');

$limited = new SubmitClient('sh_dir_test', 'https://stablecoin.hot', 15, fn (): array => ['status' => 429, 'body' => '{"error":"rate_limited"}']);
try {
    $limited->submit(['name' => 'Acme']);
    throw new RuntimeException('expected error');
} catch (StablecoinHotException $e) {
    if ($e->statusCode !== 429 || $e->errorCode !== 'rate_limited') throw new RuntimeException('bad error mapping');
}
try {
    new SubmitClient('sh_dir_test', 'https://stablecoin.hot', 0);
    throw new RuntimeException('expected invalid timeout error');
} catch (StablecoinHotException $e) {
    if ($e->errorCode !== 'invalid_options') throw new RuntimeException('bad timeout validation');
}
echo "php sdk tests passed\n";
