## Why

Private photo recognition needs predictable spending and a stable draft format.

## What Changes

- Authorize and meter remote requests, validate results and minimize data exposure.

## Capabilities

### New Capabilities

- `ai-service-backend`: Authorize and meter remote requests, validate results and minimize data exposure.

### Modified Capabilities

None.

## Impact

A TypeScript Cloudflare Worker and D1 in this repository consume ai-device-authorization decisions and supply routine-photo-import. Start with Claude Sonnet 5.5 through a replaceable adapter. Process selected sides concurrently and return independently validated results for local review.
