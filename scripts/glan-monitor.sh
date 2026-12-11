#!/bin/bash
# GLAN 有线网卡监控：插线测试 + 系统稳定性观察
# 输出：docs/glan-monitor.log（每 2 秒一行）
LOG=/Users/ppphp/WorkBuddy/2026-12-11-00-25-48/hackintosh-fujitsu-lifebook-u9311/docs/glan-monitor.log
DIAG=/Library/Logs/DiagnosticReports
BASE_DIAG=$(ls "$DIAG" 2>/dev/null | wc -l | tr -d ' ')
echo "=== GLAN MONITOR START $(date '+%F %T') baseline_diag=$BASE_DIAG ===" >> "$LOG"
while true; do
  TS=$(date '+%F %T')
  IFC=$(ifconfig -l | tr ' ' ',')
  MAUSI=$(kextstat 2>/dev/null | grep -ci mausi)
  GLAN_CC=$(ioreg -r -n GLAN 2>/dev/null | grep -m1 '"class-code"' | awk -F'= ' '{print $2}')
  CUR_DIAG=$(ls "$DIAG" 2>/dev/null | wc -l | tr -d ' ')
  LOAD=$(sysctl -n vm.loadavg | awk -F'{|}' '{print $2}')
  echo "$TS if=[$IFC] mausi=$MAUSI glan_cc=${GLAN_CC:-none} diag=$CUR_DIAG load=$LOAD" >> "$LOG"
  sleep 2
done
