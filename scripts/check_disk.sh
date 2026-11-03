#!/bin/bash
# =============================================================================
# اسکریپت نمایش کامل وضعیت هارد سرور
# استفاده: bash check_disk.sh
# =============================================================================

# رنگ‌ها
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${BOLD}${CYAN}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}${CYAN}║        💾 وضعیت کامل هارد سرور                  ║${NC}"
echo -e "${BOLD}${CYAN}╚══════════════════════════════════════════════════╝${NC}"
echo ""

# ---------------------------- اطلاعات سیستم ----------------------------
echo -e "${BOLD}${BLUE}📌 اطلاعات کلی سیستم:${NC}"
echo "─────────────────────────────────────────────────────"
echo -e "  🖥️  Hostname:    ${GREEN}$(hostname)${NC}"
echo -e "  🐧 Kernel:      ${GREEN}$(uname -r)${NC}"
echo -e "  ⏰ Uptime:      ${GREEN}$(uptime -p 2>/dev/null || uptime)${NC}"
echo -e "  📅 تاریخ:       ${GREEN}$(date '+%Y-%m-%d %H:%M:%S')${NC}"
echo ""

# ---------------------------- فضای دیسک ----------------------------
echo -e "${BOLD}${BLUE}💽 فضای دیسک (df -h):${NC}"
echo "─────────────────────────────────────────────────────"
df -h | head -1 | awk '{printf "  %-25s %8s %8s %8s %6s %s\n", $1, $2, $3, $4, $5, $6}'
echo ""
df -h --output=source,size,used,avail,pcent,target | tail -n +2 | while read line; do
  USED_PCT=$(echo "$line" | awk '{print $5}' | tr -d '%')
  if [ "$USED_PCT" -ge 90 ] 2>/dev/null; then
    COLOR=$RED; ICON="🔴"
  elif [ "$USED_PCT" -ge 70 ] 2>/dev/null; then
    COLOR=$YELLOW; ICON="🟡"
  else
    COLOR=$GREEN; ICON="🟢"
  fi
  printf "  ${ICON} ${COLOR}%-25s %8s %8s %8s %6s %s${NC}\n" \
    $(echo "$line" | awk '{print $1}') \
    $(echo "$line" | awk '{print $2}') \
    $(echo "$line" | awk '{print $3}') \
    $(echo "$line" | awk '{print $4}') \
    $(echo "$line" | awk '{print $5}') \
    $(echo "$line" | awk '{print $6}')
done
echo ""

# ---------------------------- خلاصه کل ----------------------------
echo -e "${BOLD}${BLUE}📊 خلاصه کل:${NC}"
echo "─────────────────────────────────────────────────────"
TOTAL_KB=$(df --total --block-size=1K --output=size | tail -1)
USED_KB=$(df --total --block-size=1K --output=used | tail -1)
FREE_KB=$(df --total --block-size=1K --output=avail | tail -1)

TOTAL_H=$(numfmt --to=iec --suffix=B "$TOTAL_KB"K 2>/dev/null || echo "${TOTAL_KB}K")
USED_H=$(numfmt --to=iec --suffix=B "$USED_KB"K 2>/dev/null || echo "${USED_KB}K")
FREE_H=$(numfmt --to=iec --suffix=B "$FREE_KB"K 2>/dev/null || echo "${FREE_KB}K")
USED_PCT=$((USED_KB * 100 / TOTAL_KB))

if [ "$USED_PCT" -ge 90 ]; then
  COLOR=$RED; ICON="🔴"
elif [ "$USED_PCT" -ge 70 ]; then
  COLOR=$YELLOW; ICON="🟡"
else
  COLOR=$GREEN; ICON="🟢"
fi

echo -e "  ${ICON} کل فضا:        ${BOLD}${TOTAL_H}${NC}"
echo -e "  ${ICON} استفاده شده:   ${COLOR}${BOLD}${USED_H}${NC} (${USED_PCT}%)"
echo -e "  ${ICON} آزاد:          ${GREEN}${BOLD}${FREE_H}${NC}"
echo ""

# ---------------------------- inode ----------------------------
echo -e "${BOLD}${BLUE}📁 inode (تعداد فایل‌ها):${NC}"
echo "─────────────────────────────────────────────────────"
df -i | head -1 | awk '{printf "  %-25s %8s %8s %8s %6s\n", $1, $2, $3, $4, $5}'
df -i | tail -n +2 | head -n -1 | while read line; do
  USED_PCT=$(echo "$line" | awk '{print $5}' | tr -d '%')
  if [ "$USED_PCT" -ge 90 ] 2>/dev/null; then
    COLOR=$RED; ICON="🔴"
  elif [ "$USED_PCT" -ge 70 ] 2>/dev/null; then
    COLOR=$YELLOW; ICON="🟡"
  else
    COLOR=$GREEN; ICON="🟢"
  fi
  printf "  ${ICON} ${COLOR}%-25s %8s %8s %8s %6s${NC}\n" $(echo $line)
done
echo ""

# ---------------------------- بزرگترین پوشه‌ها ----------------------------
echo -e "${BOLD}${BLUE}📦 10 پوشه بزرگ:${NC}"
echo "─────────────────────────────────────────────────────"
echo -e "  ${CYAN}مسیر${NC}                                          ${CYAN}سایز${NC}"
du -sh /* 2>/dev/null | sort -hr | head -10 | awk '{
  size = $1
  path = $2
  printf "  %-50s %s\n", path, size
}'
echo ""

# ---------------------------- بزرگترین فایل‌ها ----------------------------
echo -e "${BOLD}${BLUE}📄 10 فایل بزرگ:${NC}"
echo "─────────────────────────────────────────────────────"
find / -type f -not -path '/proc/*' -not -path '/sys/*' -size +100M \
  -exec du -h {} \; 2>/dev/null | sort -hr | head -10 | awk '{
    size = $1
    path = $2
    printf "  %-10s %s\n", size, path
  }'
echo ""

# ---------------------------- داکر ----------------------------
echo -e "${BOLD}${BLUE}🐳 وضعیت Docker:${NC}"
echo "─────────────────────────────────────────────────────"
if command -v docker &> /dev/null; then
  echo -e "  ✅ Docker نصب است: ${GREEN}$(docker --version 2>/dev/null | cut -d' ' -f3 | tr -d ',')${NC}"
  echo ""
  echo -e "  ${CYAN}Containerها:${NC}"
  docker ps -a --format "    {{.Names}} | {{.Status}} | {{.Size}}" 2>/dev/null | head -20
  echo ""
  echo -e "  ${CYAN}استفاده Docker:${NC}"
  docker system df 2>/dev/null | head -10
else
  echo -e "  ${YELLOW}⚠️  Docker نصب نیست${NC}"
fi
echo ""

# ---------------------------- دیسک فیزیکی ----------------------------
echo -e "${BOLD}${BLUE}🔧 دیسک‌های فیزیکی (lsblk):${NC}"
echo "─────────────────────────────────────────────────────"
if command -v lsblk &> /dev/null; then
  lsblk -o NAME,SIZE,TYPE,MOUNTPOINT,FSTYPE,ROTA 2>/dev/null
else
  echo "  (lsblk نصب نیست)"
  fdisk -l 2>/dev/null | grep "Disk /dev" | head -5
fi
echo ""

# ---------------------------- هشدار ----------------------------
echo -e "${BOLD}${RED}⚠️  هشدار:${NC}"
WARN=0
df -h | tail -n +2 | head -n -1 | while read line; do
  USED_PCT=$(echo "$line" | awk '{print $5}' | tr -d '%')
  if [ "$USED_PCT" -ge 90 ] 2>/dev/null; then
    echo -e "  ${RED}🔴 ${line}${NC}"
  fi
done
echo ""
echo -e "${BOLD}${GREEN}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}${GREEN}║  ✅ گزارش کامل شد                               ║${NC}"
echo -e "${BOLD}${GREEN}╚══════════════════════════════════════════════════╝${NC}"