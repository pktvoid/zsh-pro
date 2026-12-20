# Register names at startup. Load the shared picker and actions on demand.
zproject() { _zpro_lazy tools zproject "$@"; }
zgit()     { _zpro_lazy tools zgit "$@"; }
zports()   { _zpro_lazy tools zports "$@"; }
zdocker()  { _zpro_lazy tools zdocker "$@"; }
zlogs()    { _zpro_lazy tools zlogs "$@"; }
zssh()     { _zpro_lazy tools zssh "$@"; }
zbackup()  { _zpro_lazy tools zbackup "$@"; }
ztheme()   { _zpro_lazy tools ztheme "$@"; }

zdoc zproject 'выбрать проект и перейти в него' 'pick a project and enter its directory'
zdoc zgit 'статус, изменения, коммиты и ветки Git' 'Git status, changes, commits and branches'
zdoc zports 'найти локальный слушающий порт TCP или UDP' 'find a local TCP or UDP listener'
zdoc zdocker 'контейнеры Docker, журналы и управление' 'Docker containers, logs and actions'
zdoc zlogs 'журнал службы systemd или файл' 'read a systemd journal or log file'
zdoc zssh 'выбрать хост, подключиться или показать команду' 'pick an SSH host, connect or print the command'
zdoc zbackup 'экспорт профиля и настроек zconfig без истории' 'export the preset and zconfig preferences without history'
zdoc ztheme 'выбрать тему Nord или Amber' 'choose the Nord or Amber theme'
