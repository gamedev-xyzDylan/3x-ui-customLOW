# Web Module Instructions

- Wire admin routes through the existing router and preserve authentication, authorization and CSRF.
- Keep HTTP concerns in controllers. Keep business rules, transaction ownership and persistence in services.
- Apply inbound and client changes through the Runtime. Use XrayService for Xray configuration and verify Local and Remote behavior.
- Run focused Go tests and use `make gen` when Go DTOs change.
