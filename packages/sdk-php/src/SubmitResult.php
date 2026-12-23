<?php

declare(strict_types=1);

namespace StablecoinHot\Submit;

final class SubmitResult
{
    public function __construct(
        public readonly string $redirect,
        public readonly string $submissionId,
    ) {}
}
