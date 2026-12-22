# oci-vm-retry
GitHub Actions가 10분마다 Oracle Cloud Always Free Ampere A1 VM(`claude-vm`) 생성을 시도합니다.
성공하면 이슈로 알리고 워크플로를 스스로 끕니다.

필요한 Repository secrets: `OCI_USER`, `OCI_TENANCY`, `OCI_FINGERPRINT`, `OCI_REGION`, `OCI_KEY`(API 개인키 전체), `SSH_PUBKEYS`(접속용 공개키, 한 줄에 하나).
