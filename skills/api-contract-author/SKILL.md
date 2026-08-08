---
name: api-contract-author
description: |
  Write and maintain API contracts — request/response schemas, validation rules and
  OpenAPI documentation — matching the target repository's conventions. Use when adding or
  changing an endpoint, or when the documented contract has drifted from the code.
---

# API Contract Author

The contract is the part of an API that other teams build against. Treat drift between the
contract and the code as a defect, not as documentation debt.

## Validation

1. **Check the shared schema library first.** Most projects accumulate reusable pieces —
   pagination, identifiers, email, timestamps. Reuse them. Duplicated schemas drift apart,
   and the drift is discovered in production.
2. **Reject unknown fields** unless the repo's convention is deliberately permissive. Silent
   acceptance of a misspelled field is a bug that looks like a feature request.
3. **Validate identifiers by type and range**, not just presence.
4. **Constrain strings**: length bounds, format, enum where the value set is closed.
5. **Distinguish optional from nullable.** They are different contracts and clients treat
   them differently.
6. **No business logic in validators.** Shape belongs here; rules belong in the handler.

## Documentation

- Document every response the endpoint can actually return, including errors. An endpoint
  documented only for `200` is documented for the case nobody needs help with.
- Give each field a description that says something the name does not already say.
- Use realistic examples. `"string"` teaches nobody anything.
- Document auth requirements and any rate limiting.

## Prefer generation over hand-maintenance

If the framework can emit the contract from the code — schemas, types, route definitions —
generate it and commit the artefact, rather than maintaining a parallel document by hand.
Hand-written contracts drift within days of the first change; generated ones cannot.

Where generation misses something the framework does not model (custom auth headers are the
usual case), patch it in the generation step rather than editing the output by hand.

## Versioning

- Adding an optional field is backward compatible. Removing one, renaming one, tightening
  validation, or changing a type is not.
- Breaking changes need a version, a deprecation window, and a note in the changelog.

## Output

The contract file path, the fields validated, which shared schemas were reused, and
confirmation that the validator is actually wired into the route.
