# IEUM Notarize Release Files

Notarize your release files on **IEUM Chain** with a post-quantum signature (ML-DSA, NIST FIPS 204) and get a public, verifiable certificate for every file.

- Only the **SHA-256 fingerprint** is sent. Your files never leave the runner.
- Many files are bundled into **one transaction** (Merkle root), up to 1,000 per run.
- Each file gets a certificate page with time, transaction, QR code and a Merkle proof anyone can re-check.
- **Free plan: 100 files per month.** Paid plans are paid in USDT (Polygon or Tron).

## Quick start

1. Log in at <https://iem.aah.name/proof/api> and create an API key (`ipk_…`).
2. Save it as a repository secret named `IEUM_API_KEY`.
3. Add this workflow:

```yaml
name: Notarize release
on:
  release:
    types: [published]
permissions:
  contents: write
jobs:
  notarize:
    runs-on: ubuntu-latest
    steps:
      - name: Download release assets
        env: { GH_TOKEN: "${{ github.token }}" }
        run: gh release download "${{ github.event.release.tag_name }}" -R "${{ github.repository }}" -D dist
      - id: ieum
        uses: c4ei/ieum-notarize-action@v1
        with:
          api-key: ${{ secrets.IEUM_API_KEY }}
          files: dist/*
          label-prefix: ${{ github.event.release.tag_name }}/
      - name: Attach the certificate list to the release
        env: { GH_TOKEN: "${{ github.token }}" }
        run: gh release upload "${{ github.event.release.tag_name }}" ieum-notarization.json -R "${{ github.repository }}"
```

The job summary shows a table with a certificate link for each file.

## Inputs

| Name | Required | Default | Description |
|---|---|---|---|
| `api-key` | yes | | IEUM proof API key (`ipk_…`). Use a secret. |
| `files` | yes | | Paths or glob patterns, separated by newlines or spaces (`dist/*`, `**/*.zip`). |
| `label-prefix` | no | `''` | Text put before each file name in the label (e.g. the tag). |
| `output` | no | `ieum-notarization.json` | Where to write the results. |
| `api-url` | no | `https://iem.aah.name` | API base URL. |
| `wait-seconds` | no | `60` | How long to wait for confirmation. |

## Outputs

`batch-id`, `tx-hash`, `status` (`confirmed`, `sent` or `failed`), `result-file`.

## What gets stored

The fingerprint (SHA-256) of each file and the label (file name with your prefix). Labels are only visible to your account; public certificate pages show the fingerprint, time, transaction and proof, not the label. To keep file names private, notarize files whose names are not sensitive or rename them before this step.

## Verify a file

Open the certificate link and drop the file on the page, or recompute the SHA-256 yourself and check it at `https://iem.aah.name/proof/cert?hash=0x<sha256>`.

---

## 한국어

릴리스 파일의 SHA-256 지문을 이음체인(IEUM Chain)에 양자내성 서명(ML-DSA)으로 공증하고, 파일마다 누구나 확인할 수 있는 증명서를 받아요. 파일은 러너 밖으로 나가지 않고 지문만 보내요. 여러 파일은 거래 1건으로 묶여요(최대 1,000개). 매달 100건까지 무료예요.

1. <https://iem.aah.name/proof/api> 에서 AAH 로그인 후 API 키(`ipk_…`)를 만드세요.
2. 저장소 Secrets에 `IEUM_API_KEY` 로 넣으세요.
3. 위 워크플로를 `.github/workflows/notarize.yml` 로 저장하세요.

## License

MIT
