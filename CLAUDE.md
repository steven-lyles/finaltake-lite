# FinalTake Lite (public demo repo)

**Source of truth:** `finaltake_lite_spec_v1.2.md`. Read it fully before starting any milestone. Follow its build order and acceptance criteria.

## Code Conventions

### General
- Use **2-space indentation** in source code and machine-read files (Swift, JSON, YAML, etc.). Markdown and other human-read docs are exempt
- Use meaningful, descriptive names — avoid abbreviations

### File Size Guidelines
- **Keep files under 500 lines of code** — this is a soft limit for maintainability
- Files between 500-520 lines are acceptable if there's no logical break point
- Beyond 520 lines, consider refactoring into separate files
- This makes code easier to navigate, understand, and maintain

### Function and Struct Size Guidelines
- **Keep functions, struct, and class bodies under 50-60 lines** — the "one screen" rule
- If you can't see the entire function/struct in your editor window at once, it's too long
- Long functions should be refactored by:
  - Extracting helper methods for logical sub-tasks
  - Breaking complex computed properties into separate properties
  - Moving view logic into separate subview components
  - Creating extension methods for related functionality
- Benefits:
  - Easier to read and understand at a glance
  - Reduces potential bugs by isolating logic
  - More testable and debuggable
  - Encourages better modularity and reusability
- This applies to:
  - Function bodies 
  - Computed properties
  - Method implementations
  - Classes
  - Test suites and test helpers (split large suites by behavior)

### Stubbed Logic
- Mark stubs clearly with `// TODO: Implement` comments
- Use realistic placeholder data so the UI looks production-ready during development

### Documentation Standards
- Document all public APIs with clear, descriptive comments
- Keep documentation concise but complete
- Include examples in documentation when helpful
