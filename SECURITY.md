# Security Policy

## Data and credentials

- The default build keeps the recipe catalog, pantry, saved recipes and cooking history on the device. Recipe photos load from ImageKit. Barcode searches use Open Food Facts.
- Shared scans send photos to Gemini through the Vercel backend. Shared translations send recipe text. The server verifies signed Android requests and uses a server-side Gemini key. See [backend verification](backend/README.md) for limits and deployment notes.
- Personal mode stores a user-provided key in device secure storage and sends it directly to Google. Removing it in Profile clears the local key. Revoke a compromised key in Google AI Studio.
- Avoid sensitive data in scans and recipes. Keep signing files, API secrets and private environment files out of Git and public build artifacts. Treat any secret committed to a public branch as exposed and rotate it.
- Follow the [APK release guide](docs/RELEASE.md) to check the production signing certificate and file checksum.

## Reporting a Vulnerability

If you discover a security vulnerability in Sprout, please follow responsible disclosure:

1. **Do NOT report security issues via public GitHub issues.**
2. Send an email to the project maintainer at **krishh19.dev@gmail.com** with:
   - A clear description of the vulnerability.
   - Steps to reproduce or proof-of-concept (PoC) code.
   - Potential impact of the issue.
3. You will receive an acknowledgment within **48 hours**.
4. We will coordinate a timeline for remediation and public advisory release.

Thank you for helping keep Sprout and our users safe!
