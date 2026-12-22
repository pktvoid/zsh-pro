zsh-pro 0.6.1                                    Ubuntu 26.04 LTS · amd64
=========================================================================

Русское руководство    https://github.com/pktvoid/zsh-pro/blob/v0.6.1/README.ru.md
English                https://github.com/pktvoid/zsh-pro/blob/v0.6.1/README.md
Пакет и отчёты         https://github.com/pktvoid/zsh-pro/releases/tag/v0.6.1

После установки DEB полные руководства доступны без сети в каталоге
/usr/share/doc/zsh-pro/ под именами README.ru.md и README.md.

ОБНОВЛЕНИЕ

Если у вас DEB версии 0.4.0 или новее, выполните от обычного пользователя

    zupdate && exec zsh

Команда zupdate --check только сравнит версии. Обновление сохраняет
настройки, выбранный профиль, оформление терминала и оболочку входа.

ПЕРВАЯ УСТАНОВКА

В Ubuntu 26.04 amd64 откройте Bash от обычного пользователя. Понадобятся
интернет, wget и sudo. Скопируйте блок целиком.

(
  work=$(mktemp -d) && cd "$work" || exit 1
  trap 'rm -rf -- "$work"' EXIT
  wget -q https://github.com/pktvoid/zsh-pro/releases/download/v0.6.1/install-release.sh &&
  echo 'a16c9f70d369338998bdbd2079180d54accc31195604237a1663260bb328f6e8  install-release.sh' | sha256sum -c - &&
  bash install-release.sh
) && exec zsh

Стрелки вверх и вниз выбирают строку. Влево, вправо или Enter меняют
значение. Клавиша s запускает установку, q отменяет её до загрузки DEB.
APT может обновить зависимости. В меню можно оставить оболочку входа
и оформление без изменений.

    Minimal     Zsh, curl, jq, fzf и шесть плагинов
    Server      Minimal, tmux и ripgrep
    Developer   Git, Python, поиск по файлам, bat, eza и Starship
    DevOps      Git, Python, поиск по файлам, grc, tmux и Starship
    Full        все программы из набора, выбран по умолчанию

Повторный выбор профиля       zsh-pro-install --interactive
Просмотр состава              zsh-pro-install --dry-run --preset=devops
Проверка после установки      zdoctor

ВАРИАНТ БЕЗ СЕТИ

На машине с интернетом выполните
    gh attestation trusted-root > trusted-root.jsonl

Передайте trusted-root.jsonl по доверенному каналу. Скопируйте из выпуска
v0.6.1 файлы zsh-pro_amd64.deb и provenance.jsonl. На целевой машине
понадобится GitHub CLI с поддержкой автономной проверки аттестаций.
Перейдите в папку с тремя файлами и выполните

gh attestation verify zsh-pro_amd64.deb \
  --bundle provenance.jsonl --custom-trusted-root trusted-root.jsonl \
  --repo pktvoid/zsh-pro --signer-workflow pktvoid/zsh-pro/.github/workflows/test.yml \
  --source-ref refs/tags/v0.6.1 --deny-self-hosted-runners &&
sudo dpkg -i ./zsh-pro_amd64.deb &&
zsh-pro-install --interactive --no-root && exec zsh

ПОВСЕДНЕВНАЯ РАБОТА

    F1 или Alt+/       поиск команд и клавиш, Enter вставляет команду
    Tab                автодополнение
    Ctrl+R или Alt+R   поиск во всей истории или в текущем проекте
    Ctrl+T или Alt+C   вставка пути или переход в каталог
    Ctrl+Space         принять подсказку
    zproject ~/src     перейти в выбранный подкаталог
    zgit               проверить изменения и выбрать ветку
    zports             найти локальный порт TCP или UDP через ss
    zdocker            посмотреть журнал, порты и ресурсы контейнера
    zlogs              открыть журнал службы systemd
    zlogs "app log"    прочитать файл или следить за новыми строками
    zssh               показать команду или подключиться к выбранному хосту
    ztheme amber       сохранить тему Amber
    zbackup            экспортировать профиль и настройки в новый файл
    zconfig            изменить настройки оболочки
    zconfig --show     показать сохранённые значения
    exec zsh           применить изменения в текущем терминале

Для истории без записи в текущем сеансе введите zprivate on отдельной
строкой до приватной команды. Возобновить запись можно через zprivate off.
Внешние журналы и прокрутка терминала остаются независимыми.

ВОССТАНОВЛЕНИЕ

Если Zsh не открывается, запустите zsh -f и выполните
    zsh-pro-install --rollback

Из работающего терминала доступна команда
    zupdate --rollback && exec zsh

Для отката нужно предыдущее поколение профиля. Пакеты и личные настройки
сохраняются. Резервные копии заменённых файлов лежат рядом с оригиналами.
Личные изменения вносите в ~/.zshrc.local. Для удаления профиля выполните
zsh-pro-install --uninstall от его владельца. Зависимости APT останутся.
