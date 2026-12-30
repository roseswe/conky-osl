#!/usr/bin/env bash
# @(#) $Id: setup_conky.sh,v 1.2 2026/12/29 10:40:53 ralph Exp $
# -------------------------------------------------------------------------
# $Header: /home/cvs/src/unix/conky-osl/setup_conky.sh,v 1.2 2026/12/29 10:40:53 ralph Exp $
# vim:ts=8:sw=4:sts=4
# coding: utf-8 -*- http://rose-swe.bplaced.net/ - (c) by Ralph Roth, ROSE SWE
# -------------------------------------------------------------------------
# Adapts conky-osl.conf to the local host:
#   1. Active network interface (default route -> physical UP link -> fallback)
#   2. CPU temperature hwmon sensor (Intel coretemp / AMD k10temp / fallback)
#   3. Universal GPU usage helper (~/.config/conky/gpu_usage.sh) for AMD/Intel/NVIDIA

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_CONF="${SCRIPT_DIR}/conky-osl.conf"
OUT_CONF="${SCRIPT_DIR}/conky-osl-fixedlan.conf"
CONKY_DIR="${HOME}/.config/conky"
GPU_HELPER="${CONKY_DIR}/gpu_usage.sh"

if [[ ! -r "${SRC_CONF}" ]]; then
    echo "$0: ERROR - cannot read ${SRC_CONF}" >&2
    exit 1
fi

# --- 1. Detect active network interface (LAN or Wi-Fi) -------------------
VIRT_RE='^(lo|docker.*|br-.*|virbr.*|veth.*|vnet.*|tun.*|tap.*|wg.*|tailscale.*|podman.*)$'

LANIF=$(ip route show default 2>/dev/null \
    | awk '/^default/ {for (i=1; i<=NF; i++) if ($i=="dev") {print $(i+1); exit}}')

if [[ -z "${LANIF}" ]]; then
    LANIF=$(ip -o link show up 2>/dev/null \
        | awk -F': ' '{sub(/@.*/, "", $2); print $2}' \
        | grep -Ev "${VIRT_RE}" \
        | sort | head -n 1)
fi

if [[ -z "${LANIF}" ]]; then
    LANIF=$(ls -1 /sys/class/net 2>/dev/null \
        | grep -Ev "${VIRT_RE}" \
        | sort | head -n 1)
fi

LANIF="${LANIF:-eth0}"
echo "$0: Using network interface [${LANIF}]"

# --- 2. Detect CPU temperature hwmon driver & index ----------------------
HWMON_NAME="coretemp"
HWMON_IDX="1"

detect_cpu_hwmon() {
    local target dir name f label idx
    for target in coretemp k10temp zenpower cpu_thermal thinkpad acpitz; do
        for dir in /sys/class/hwmon/hwmon*; do
            [[ -r "${dir}/name" ]] || continue
            read -r name < "${dir}/name"
            [[ "${name}" == "${target}" ]] || continue

            # Prefer package / die / Tctl labels when available
            for f in "${dir}"/temp*_label; do
                [[ -r "${f}" ]] || continue
                read -r label < "${f}"
                if [[ "${label}" =~ ^(Package|Tctl|Tdie|CPU) ]]; then
                    idx="${f##*/temp}"
                    idx="${idx%_label}"
                    if [[ -r "${dir}/temp${idx}_input" ]]; then
                        HWMON_NAME="${name}"
                        HWMON_IDX="${idx}"
                        return 0
                    fi
                fi
            done

            # Fallback to first readable tempN_input of this sensor
            for f in "${dir}"/temp*_input; do
                [[ -r "${f}" ]] || continue
                idx="${f##*/temp}"
                idx="${idx%_input}"
                HWMON_NAME="${name}"
                HWMON_IDX="${idx}"
                return 0
            done
        done
    done
    return 1
}

if detect_cpu_hwmon; then
    echo "$0: Using CPU temperature sensor [hwmon ${HWMON_NAME} temp ${HWMON_IDX}]"
else
    echo "$0: No specific CPU hwmon found, keeping default [${HWMON_NAME} temp ${HWMON_IDX}]"
fi

# --- 3. Install universal GPU usage helper (AMD / NVIDIA / Intel) --------
mkdir -p "${CONKY_DIR}"

cat << 'EOF' > "${GPU_HELPER}"
#!/usr/bin/env bash
# Universal GPU load (0..100) for Conky: AMD, NVIDIA, Intel (+ hybrid laptops)

shopt -s nullglob

CACHE_DIR="${XDG_RUNTIME_DIR:-/tmp}"
CACHE_FILE="${CACHE_DIR}/conky_gpu_${UID:-$(id -u)}"

# Return 1s-cached value so execi + execibar in the same Conky tick poll only once
if [[ -r "${CACHE_FILE}" ]]; then
    now=$(date +%s)
    mtime=$(stat -c %Y "${CACHE_FILE}" 2>/dev/null || echo 0)
    if (( now - mtime <= 1 )); then
        cat "${CACHE_FILE}"
        exit 0
    fi
fi

max_usage=-1

# 1) NVIDIA (skip if hybrid dGPU is suspended in runtime PM to avoid waking it)
nv_active=0
for dev in /sys/bus/pci/drivers/nvidia/[0-9a-fA-F]*:*; do
    state="active"
    [[ -r "${dev}/power/runtime_status" ]] && read -r state < "${dev}/power/runtime_status"
    if [[ "${state}" != "suspended" ]]; then
        nv_active=1
        break
    fi
done

if (( nv_active == 1 )) && command -v nvidia-smi >/dev/null 2>&1; then
    nv_val=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null \
        | awk '/^[[:space:]]*[0-9]+/ {if ($1+0 > m) m=$1+0; ok=1} END {if (ok) print int(m)}')
    if [[ "${nv_val}" =~ ^[0-9]+$ ]] && (( nv_val > max_usage )); then
        max_usage=${nv_val}
    fi
fi

# 2) AMD (amdgpu / radeon via sysfs gpu_busy_percent, skipping suspended dGPUs)
for busy_file in /sys/class/drm/card[0-9]*/device/gpu_busy_percent; do
    dev_dir="${busy_file%/gpu_busy_percent}"
    state="active"
    [[ -r "${dev_dir}/power/runtime_status" ]] && read -r state < "${dev_dir}/power/runtime_status"
    [[ "${state}" == "suspended" ]] && continue

    if [[ -r "${busy_file}" ]] && read -r amd_val < "${busy_file}"; then
        if [[ "${amd_val}" =~ ^[0-9]+$ ]] && (( amd_val > max_usage )); then
            max_usage=${amd_val}
        fi
    fi
done

# 3) Intel (i915 / xe): prefer intel_gpu_top if permitted, else sysfs frequency ratio
intel_present=0
for _ in /sys/bus/pci/drivers/i915/[0-9a-fA-F]*:* /sys/bus/pci/drivers/xe/[0-9a-fA-F]*:*; do
    intel_present=1
    break
done

if (( intel_present == 1 && max_usage < 0 )); then
    intel_done=0

    if command -v intel_gpu_top >/dev/null 2>&1; then
        in_val=$(timeout 0.6 intel_gpu_top -J -s 150 2>/dev/null | awk '
            /"period"[[:space:]]*:/ { s++; if (s >= 3) exit }
            s == 2 && /"busy"[[:space:]]*:/ {
                v = $0
                sub(/.*"busy"[[:space:]]*:[[:space:]]*/, "", v)
                sub(/[^0-9.].*/, "", v)
                if ((v + 0) > m) m = v + 0
            }
            END { if (s >= 2) printf "%d\n", int(m + 0.5); else exit 1 }
        ')
        if [[ "${in_val}" =~ ^[0-9]+$ ]]; then
            max_usage=${in_val}
            intel_done=1
        fi
    fi

    # Fallback without root/CAP_PERFMON: scale active frequency between min and max
    if (( intel_done == 0 )); then
        for card in /sys/class/drm/card[0-9]*; do
            act="" min="" max=""
            # i915 single-GT
            if [[ -r "${card}/gt_act_freq_mhz" ]]; then
                read -r act < "${card}/gt_act_freq_mhz"
                [[ -r "${card}/gt_RPn_freq_mhz" ]] && read -r min < "${card}/gt_RPn_freq_mhz"
                [[ -r "${card}/gt_max_freq_mhz" ]] && read -r max < "${card}/gt_max_freq_mhz"
            fi
            # i915 multi-GT
            if [[ -z "${act}" ]]; then
                for gt in "${card}"/gt/gt[0-9]*; do
                    [[ -r "${gt}/rps_act_freq_mhz" ]] || continue
                    read -r act < "${gt}/rps_act_freq_mhz"
                    [[ -r "${gt}/rps_RPn_freq_mhz" ]] && read -r min < "${gt}/rps_RPn_freq_mhz"
                    [[ -r "${gt}/rps_max_freq_mhz" ]] && read -r max < "${gt}/rps_max_freq_mhz"
                    break
                done
            fi
            # xe driver (Core Ultra / newer kernels)
            if [[ -z "${act}" ]]; then
                for fq in "${card}"/device/tile[0-9]*/gt[0-9]*/freq[0-9]*; do
                    [[ -r "${fq}/act_freq" ]] || continue
                    read -r act < "${fq}/act_freq"
                    [[ -r "${fq}/min_freq" ]] && read -r min < "${fq}/min_freq"
                    [[ -r "${fq}/max_freq" ]] && read -r max < "${fq}/max_freq"
                    break
                done
            fi

            if [[ "${act}" =~ ^[0-9]+$ && "${max}" =~ ^[0-9]+$ ]] && (( max > 0 )); then
                min="${min:-0}"
                if (( act <= min )); then
                    pct=0
                elif (( max > min )); then
                    pct=$(( (act - min) * 100 / (max - min) ))
                else
                    pct=$(( act * 100 / max ))
                fi
                (( pct > max_usage )) && max_usage=${pct}
            fi
        done
    fi
fi

(( max_usage < 0 )) && max_usage=0
(( max_usage > 100 )) && max_usage=100

printf '%d\n' "${max_usage}" | tee "${CACHE_FILE}" 2>/dev/null || printf '%d\n' "${max_usage}"
EOF

chmod 755 "${GPU_HELPER}"

# Short status summary about detected GPU drivers on this machine
GPU_DRIVERS=$(ls -l /sys/class/drm/card[0-9]*/device/driver 2>/dev/null \
    | awk -F'/' '{print $NF}' | sort -u | tr '\n' ' ')
echo "$0: Installed ${GPU_HELPER} (detected DRM drivers: ${GPU_DRIVERS:-none})"

if [[ " ${GPU_DRIVERS} " == *" i915 "* || " ${GPU_DRIVERS} " == *" xe "* ]]; then
    if ! command -v intel_gpu_top >/dev/null 2>&1; then
        echo "[!] $0: Note (Intel GPU): using sysfs frequency fallback. Install 'intel-gpu-tools' + cap_perfmon for exact 3D engine load."
    fi
fi

# --- 4. Render host-adapted Conky configuration --------------------------
sed -e "s/eth0/${LANIF}/g" \
    -e "s/\${hwmon coretemp temp 1}/\${hwmon ${HWMON_NAME} temp ${HWMON_IDX}}/g" \
    < "${SRC_CONF}" > "${OUT_CONF}"
RC=$?

if [[ "${RC}" -eq 0 ]]; then
    cp "${OUT_CONF}" "${CONKY_DIR}/conky.conf"
    RC=$?
    [[ "${RC}" -eq 0 ]] && echo "$0: Updated ${CONKY_DIR}/conky.conf"
fi

exit "${RC}"