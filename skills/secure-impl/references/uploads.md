# Accepting files from users

## Decide what actually needs to reach the server

This is a security decision disguised as a bandwidth decision. Whatever lands on your server becomes your responsibility: its storage, its access control, its deletion, and the incident if it leaks.

Ask in this order:
1. Can the work happen entirely in the browser? (transcoding, rendering, font loading, preview generation)
2. If not, can a derived artifact be sent instead of the original? (extracted audio instead of the video; a hash instead of the file)
3. Only if neither works, accept the original — and set a retention policy at the same time you write the upload handler, not later.

## Minimum validation on every upload endpoint

- **Allowlist extensions.** Never blocklist; the set of dangerous extensions is open-ended.
- **Verify content, not the name.** Check magic bytes / sniff the actual container. A file named `.mp3` can be an executable, and the extension is attacker-controlled.
- **Cap size per file, server-side.** Uncapped uploads exhaust disk and inflate the storage bill. A client-side cap is not a cap.
- **Regenerate the filename.** Store under a server-generated random ID. User-supplied names carry path traversal (`../`), null bytes, and collisions.
- **Store outside the web root**, or in object storage with public listing disabled.

## Three formats that need more than extension checks

- **SVG is executable.** It can carry `<script>` and event handlers, so allowlisting `.svg` on an endpoint whose output is served from your own origin is an XSS route. Sanitize it, serve it from a separate origin, or force `Content-Disposition: attachment`.
- **Archives decompress unboundedly.** A small zip can expand to fill the disk. Cap the decompressed size and the entry count, and reject nested archives, before extracting anything.
- **Image and document parsers are attack surface.** ImageMagick, ffmpeg, and PDF libraries have a long CVE history and often run with more privilege than they need. Keep them current, run them in a sandbox or a separate worker, and never pass a user-supplied filename into their command line.

## Signed upload URLs

If uploading directly to object storage with a presigned URL, the constraints (max size, content type, expiry, key prefix) must be baked into the signature by the server. A presigned URL generated with loose parameters is an open write endpoint.

## Retention

Write the deletion path in the same change as the upload path. Answer: how long does this live, who can delete it, and what deletes the orphans when a user deletes their account? An upload feature without a deletion path is a growing liability.
