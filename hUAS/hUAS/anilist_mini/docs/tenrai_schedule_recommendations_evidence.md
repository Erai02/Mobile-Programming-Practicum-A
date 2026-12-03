# Tenrai schedule and recommendation evidence

Verified against the live API on 2026-11-14.

## Official capability evidence

- Tenrai API reference and limits: https://api.tenrai.org/llms.txt
- Machine-readable OpenAPI definition: https://api.tenrai.org/documentation/openapi.json
- Human documentation: https://api.tenrai.org/documentation

The OpenAPI definition documents:

- `GET /v1/schedules` as the weekly broadcast schedule of airing anime. It accepts `filter` values `monday` through `sunday` (plus `unknown` and `other`), `page`, `limit`, and SFW filters.
- `GET /v1/recommendations/anime` as recent user-authored anime recommendation pairs, with pagination.
- `GET /v1/anime/{id}/recommendations` as recommendations for fans of one MAL anime ID.

## Live endpoint checks

- https://api.tenrai.org/v1/schedules?filter=monday&limit=2&page=1&sfw returned HTTP 200, two Monday entries, and pagination reporting seven matching entries. Returned entries included `Currently Airing`, `airing: true`, and structured broadcast fields such as `Mondays at 21:30 (JST)`.
- https://api.tenrai.org/v1/schedules?filter=monday&limit=50&page=1&sfw returned HTTP 200 with all seven current Monday entries and `has_next_page: false`.
- https://api.tenrai.org/v1/recommendations/anime?limit=2 returned HTTP 200 with two recent recommendation records. Each record contained a pair of anime entries, recommendation text, date, and MAL user metadata.
- https://api.tenrai.org/v1/anime/1/recommendations returned HTTP 200 with 166 recommendations for Cowboy Bebop at verification time. Each item contained one recommended anime entry and a vote count.

Counts and current titles are observations, not stable API guarantees.

## Schedule page integration

```dart
SchedulePage(
  // Optional; defaults to the device's current weekday.
  initialDay: 'monday',
  // Optional; receives the selected MAL anime ID.
  onAnimeTap: (malId) {
    // Resolve/open the host app's detail route here.
  },
  // Optional injectable package:http client; useful for testing/lifecycle control.
  client: client,
)
```

The page calls `package:http` directly, applies Tenrai's server-side day filter, follows pagination, spaces multi-page requests below the public burst limit, requests SFW filtering, and exposes loading, retryable error, empty, image fallback, and day-selection states.

## Limitations

- Tenrai describes v1 as beta and public responses may be cached for hours; the schedule should not be treated as a real-time episode-release guarantee.
- Displayed broadcast times retain the API-provided timezone (usually JST); this page intentionally does not claim local-time conversion.
- Recommendations are public MAL community recommendations, not personalized recommendations based on a signed-in user's history. Tenrai v1 does not provide user profiles or user anime lists.
- Public access is documented at 4 requests/second and 120 requests/minute. The page delays between pagination requests and shows an explicit message for HTTP 429.
- This work does not schedule or deliver notifications.
