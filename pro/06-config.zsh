zconfig() { _zpro_lazy zconfig "$@"; }
zdoc zconfig "настройки профиля, zconfig --show для просмотра" "profile settings, zconfig --show to inspect"
if (( $+commands[zupdate] )); then
  zdoc zupdate "обновить пакет, --check проверить, --rollback откатить профиль" "upgrade the package, --check versions, --rollback profile"
fi
