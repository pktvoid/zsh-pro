zsh-pro — терминал «как у тимлида»
=====================================

Одна команда для Ubuntu 26.04 amd64 (запусти в Bash от своего пользователя):
    (command -v gh >/dev/null || sudo apt-get install -y gh) && (d=$(mktemp -d) && cd "$d" && gh_url=https://github.com/pktvoid/zsh-pro/releases/download/v0.3.0 && wget -q "$gh_url/zsh-pro_amd64.deb" "$gh_url/provenance.jsonl" && gh attestation verify zsh-pro_amd64.deb --bundle provenance.jsonl --repo pktvoid/zsh-pro --signer-workflow pktvoid/zsh-pro/.github/workflows/test.yml --source-ref refs/tags/v0.3.0 && sudo dpkg -i zsh-pro_amd64.deb) && zsh-pro-install --no-root && exec zsh

Установка из локальной копии репозитория:
    # Открой каталог, где находятся install.sh и папка vendor.
    bash install.sh --no-root
    exec zsh

Для Ubuntu 26.04 amd64 (в том числе WSL этой версии) в vendor/ubuntu-26.04-amd64
лежат пакеты Zsh, Starship, fzf, eza, tmux и остальных программ с зависимостями.
Установщик проверяет SHA-256 и даёт APT только локальный файловый источник.
Для другой системы или архитектуры нужен заранее установленный системный Zsh.
Дополнительные утилиты на таких системах используются при их наличии.

Шесть плагинов устанавливаются из vendor/plugins. Архивы входят в обычный ZIP
репозитория. На Ubuntu 26.04 amd64 для подходящей сборки Zsh загружается готовый
C-модуль fzf-tab. Проверка: zmodload -e aloxaf/fzftab && echo native
Для сравнения можно открыть сеанс с реализацией на Zsh: ZSH_PRO_FZF_TAB_NATIVE=0 zsh
Получить обновление можно, взяв новую копию репозитория и снова
запустив install.sh. Готовая версия плагинов переключается в ~/.zsh/zsh-pro-vendor.
Старая папка ~/.zsh/plugins с личными правками сохраняется. Сетевые команды,
которые пользователь запускает сам (например, netcheck и ssh), работают как обычно.

Для root (sudo -i / su -) тот же вид и конфиг:
    bash install.sh --root          (без параметра установщик сам спросит; --no-root — не спрашивать)
У root свой ~/.zshrc — если там остался oh-my-zsh, он и ругался «plugin ... not found». Старый файл
сохраняется как /root/.zshrc.bak-….

Старые ~/.zshrc, ~/.tmux.conf и starship.toml сохраняются рядом с датой в имени (*.bak-ГГГГММДД-…).
Установщик ставит JetBrainsMono Nerd Font Mono из папки fonts/JetBrainsMono (четыре начертания,
Nerd Fonts v3.4.0). При запуске из локального Ptyxis установщик выбирает шрифт и сохраняет
текущий размер текста. В других терминалах выбери это семейство в настройках профиля.
В локальном Ptyxis установщик включает для текущего профиля палитру Visual Studio Dark
с графитовым фоном #1E1E1E и прозрачностью 14 %. Настройка применяется к фону окна.
В WSL установщик также регистрирует шрифт в Windows через PowerShell. Если шрифт ещё не виден,
закрой и заново открой приложение терминала. При работе по SSH шрифт выбирается на компьютере клиента.
Личные настройки — в ~/.zshrc.local (установщик его не трогает).

Параметр --apt-quiet включает построчный вывод apt в Ubuntu и Debian. При изменении ширины окна
sudo apt update сохраняет строки репозиториев и сообщения об ошибках. Настройка действует
для всех пользователей. Чтобы разово увидеть обычный индикатор, выполни sudo apt -q=0 update.
Файл настройки — /etc/apt/apt.conf.d/90zsh-pro-output. Параметр --apt-default удаляет неизменённую настройку комплекта.
Без параметров установщик сохраняет существующее поведение APT.

Авто-venv выключен. Для своих проектов добавь в ~/.zshrc.local обе строки:
    ZSH_TRUSTED_PROJECTS=("$HOME/src/my-app")
    ZSH_AUTO_VENV=1
Оболочка меняет PATH и VIRTUAL_ENV, не выполняя activate. В доверенных каталогах включаются
проектные дополнения Capistrano и Bundler. Команда please подставляет строку с sudo для проверки.
Однобуквенные глобальные алиасы включаются параметром ZSH_GLOBAL_ALIASES=1.

При первом открытии Zsh появится енот в круге лучей. Слева от знака — небольшой отступ,
справа — сведения о текущей машине. В узком окне заставка использует компактный вид.
Заставка показывается один раз для каждого пользователя. Посмотреть её снова можно командой zwelcome.

Главное:
    Alt+/  (или F1)   палитра: все команды и клавиши с поиском
    zhelp             короткая шпаргалка

Состав:
    zshrc            основной конфиг            → ~/.zshrc
    pro/*.zsh        модули                     → ~/.zsh/pro/
      00-core        общие помощники
      10-guard       защита от опасных команд + режим PROD
      20-history     секреты не попадают в историю; Alt+R — история проекта
      30-dirs        авто-venv, сводка git при cd, список файлов
      40-sys         sysbrief, netcheck, killport, sshf, sshm, zshtime
      45-welcome     заставка при первом запуске и команда zwelcome
      50-work        gstandup, gteam, gfix, note/notes, remind, уведомления, devsetup
      60-clip        clip — буфер обмена, работающий и по SSH
      90-palette     палитра команд
    starship.toml    промпт (powerline)         → ~/.config/starship.toml
                     слева: имя пользователя (root — красная с ⚡), папка, ветка git; справа: время, ⏱, код ошибки
    tmux.conf        tmux (префикс Ctrl+A)      → ~/.tmux.conf

Модуль не нужен? Переименуй его, например 30-dirs.zsh → 30-dirs.zsh.off.

Полезные переключатели для ~/.zshrc.local:
    ZSH_PROMPT_HOST=1         всегда показывать @хост в плашке (по SSH он показывается сам)
    ZSH_AUTO_LS=              не показывать файлы после cd
    ZSH_NOTIFY_AFTER=60       уведомлять о командах дольше 60 с (0 — выкл)
    ZSH_AUTO_TMUX=1           при входе по SSH сразу в tmux-сессию «work»
    ZSH_NO_BRIEF=1            не показывать сводку сервера при входе по SSH
    ZSH_NO_WELCOME=1          пропустить автоматическую заставку
    ZSH_PROJECTS=~/projects   папка с репозиториями для gstandup
    ZSH_PROD_REGEX='(^|[^a-z])(prod|live)([^a-z]|$)'   какие имена хостов считать боевыми
    ZSH_DANGER_PATTERNS+=('регулярка@@предупреждение')  своё правило защиты
