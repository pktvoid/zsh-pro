#!/usr/bin/env bash
# Мост для проверки на тестовой ВМ (без сети и SSH): выполняет скрипты, которые появляются
# в tests/queue/*.sh (общая папка VMware), и пишет их вывод в tests/queue/*.out.
#   Запуск в ВМ:   bash /mnt/hgfs/zsh-pro/tests/vmagent.sh        Остановить: Ctrl+C
# ТОЛЬКО для тестовой машины: всё, что положено в queue/, выполняется от твоего пользователя.
Q="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/queue"
mkdir -p "$Q"
echo "vmagent: жду команды в $Q  (Ctrl+C — выход)"
sudo -n true 2>/dev/null && echo "sudo без пароля: есть" || echo "sudo без пароля: НЕТ — apt в install.sh не сработает"
while true; do
  for f in "$Q"/*.sh; do
    [[ -e $f ]] || continue
    name=${f%.sh}
    mv "$f" "$name.run" || continue
    echo ">> $(date +%T) $(basename "$f")"
    ( cd ~ && TERM=xterm-256color timeout 1200 bash "$name.run" ) >"$name.tmp" 2>&1 </dev/null
    echo "__EXIT=$?" >>"$name.tmp"
    mv "$name.tmp" "$name.out"; rm -f "$name.run"
    echo "   готово: $(basename "$name.out")"
  done
  sleep 1
done
