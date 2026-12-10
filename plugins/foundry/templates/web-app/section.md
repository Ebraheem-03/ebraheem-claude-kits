## Web app rules

- Check every UI change in the browser at a phone width and a desktop width before saying it is done. Use `/check-ui`.
- Keep pages usable by keyboard and screen reader: labels on inputs, alt text on images, visible focus.
- Don't add a client-side dependency for something the framework or the platform already does.
- Never deploy or publish from Claude Code; `npm publish` is blocked in `.claude/settings.json`. Deploys go through CI.
