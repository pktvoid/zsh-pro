#!/usr/bin/env bash
# Проверка zsh-pro на Linux-машине (ВМ). Запуск в ВМ:
#     bash /mnt/hgfs/zsh-pro/tests/vmtest.sh            # установка + проверки
#     bash /mnt/hgfs/zsh-pro/tests/vmtest.sh --no-install   # только проверки
# Отчёт пишется в tests/vmtest.log рядом со скриптом (виден и на Windows).
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="$SRC/tests/vmtest.log"
exec > >(tee "$LOG") 2>&1
failed=0

echo "== система: $(. /etc/os-release; echo "$PRETTY_NAME") · $(uname -r) · $(date '+%F %T')"

if [[ $1 != --no-install ]]; then
  echo "== install.sh (sudo/chsh спросят пароль — введи его сам)"
  bash "$SRC/install.sh" || exit $?
fi

if [[ ! -d ~/.zsh/pro ]] || ! grep -q 'МОДУЛИ' ~/.zshrc 2>/dev/null; then
  echo "!! zsh-pro не установлен (~/.zsh/pro нет или ~/.zshrc чужой) — проверять нечего, смотри ошибки install.sh выше"
  exit 1
fi
echo "== синтаксис (zsh -n)"
for f in ~/.zshrc ~/.zsh/pro/*.zsh; do
  if out=$(zsh -n "$f" 2>&1); then echo "  ok   $f"; else echo "  FAIL $f"; echo "$out"; failed=1; fi
done

echo "== ошибки при старте интерактивного zsh (пусто — хорошо)"
out=$(zsh -i -c 'exit 0' 2>&1 >/dev/null) || failed=1
if [[ -n $out ]]; then printf '%s\n' "$out"; failed=1; fi

echo "== функциональные проверки"
zsh -i "$SRC/tests/checks.zsh" 2>&1 || failed=1
echo "== готово: $LOG"
exit "$failed"
