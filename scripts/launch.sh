#!/usr/bin/env bash
# 한 번 실행될 때 ATTEMPTS번 시도. 공개 로그에 ID/IP를 출력하지 않음.
set -uo pipefail
OCPUS=${OCPUS:-1}; MEM=${MEM:-6}; NAME=${NAME:-claude-vm}
ATTEMPTS=${ATTEMPTS:-4}; WAIT=${WAIT:-60}
C="$OCI_TENANCY"
done_out() { echo "done=true" >> "$GITHUB_OUTPUT"; }

COUNT=$(oci compute instance list -c "$C" --all --display-name "$NAME" \
  --query 'length(data[?"lifecycle-state"!=`TERMINATED`])' --raw-output 2>/dev/null)
if [ "${COUNT:-0}" != "0" ] && [ -n "$COUNT" ]; then
  echo "이미 $NAME 인스턴스가 있습니다. 종료."; done_out; exit 0
fi

ADS=$(oci iam availability-domain list -c "$C" --query 'data[].name' --raw-output | tr -d '[]", ' | grep -v '^$')
SUBNET=$(oci network subnet list -c "$C" --all \
  --query 'data[?"prohibit-public-ip-on-vnic"==`false`] | [0].id' --raw-output)
IMG=""
for V in 26.04 24.04; do
  IMG=$(oci compute image list -c "$C" --operating-system "Canonical Ubuntu" \
    --operating-system-version "$V" --shape VM.Standard.A1.Flex \
    --sort-by TIMECREATED --sort-order DESC --query 'data[0].id' --raw-output 2>/dev/null)
  [ -n "$IMG" ] && [ "$IMG" != "null" ] && break
done
if [ -z "$SUBNET" ] || [ "$SUBNET" = "null" ]; then echo "공용 서브넷 없음"; exit 1; fi
if [ -z "$IMG" ] || [ "$IMG" = "null" ]; then echo "Ubuntu 이미지 없음"; exit 1; fi
echo "Ubuntu $V 로 시도합니다."

for i in $(seq 1 "$ATTEMPTS"); do
  for AD in $ADS; do
    echo "[$(date -u '+%H:%M:%S') UTC] 시도 $i/$ATTEMPTS"
    OUT=$(timeout 120 oci --no-retry compute instance launch -c "$C" --availability-domain "$AD" \
      --shape VM.Standard.A1.Flex --shape-config "{\"ocpus\":$OCPUS,\"memoryInGBs\":$MEM}" \
      --image-id "$IMG" --subnet-id "$SUBNET" --assign-public-ip true \
      --display-name "$NAME" --ssh-authorized-keys-file pubkeys.txt \
      --user-data-file vm/cloud-init.yaml 2>&1)
    if echo "$OUT" | grep -q '"lifecycle-state"'; then
      echo "성공!"; done_out; exit 0
    elif echo "$OUT" | grep -qiE 'capacity|TooManyRequests|InternalError|^$'; then
      echo "  → 용량 부족, 다음에 다시 시도"
    else
      echo "$OUT" | grep -iE '"(code|message)"' | head -5
      echo "용량 부족 외의 오류입니다. 설정을 확인하세요."; exit 1
    fi
  done
  [ "$i" -lt "$ATTEMPTS" ] && sleep "$WAIT"
done
echo "이번 실행에서는 실패. 10분 뒤 다시 시도합니다."
