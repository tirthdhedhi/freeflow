# Security policy

Submix is currently preparing its first public release under its current identity. Security fixes target the latest development branch and current release; older development snapshots have no separate support guarantee.

Please report suspected vulnerabilities privately through GitHub's **Security → Report a vulnerability**, if that repository feature is enabled. Do not post exploits, credentials, private device identifiers, or sensitive logs in a public issue. If private reporting is unavailable, open a minimal issue asking the maintainer for a private reporting channel without including vulnerability details.

Include the affected version, macOS version, reproduction conditions, impact, and a minimal non-sensitive demonstration. Never attach captured user audio. There is no guaranteed response time or paid bounty program.

Audio processing is local. See `docs/PRIVACY.md` for permission and network behavior. Release checksums verify download integrity against the published value; they do not provide Apple notarization or a Developer ID identity. Current ad-hoc packages must be clearly identified as not notarized.
