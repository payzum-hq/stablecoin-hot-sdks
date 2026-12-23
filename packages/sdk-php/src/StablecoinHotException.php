<?php

declare(strict_types=1);

namespace StablecoinHot\Submit;

use RuntimeException;

final class StablecoinHotException extends RuntimeException
{
    public function __construct(
        string $message,
        public readonly int $statusCode,
        public readonly string $errorCode,
        public readonly string $rawBody = '',
    ) {
        parent::__construct($message);
    }
}
