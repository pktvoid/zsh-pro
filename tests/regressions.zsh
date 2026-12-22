# По проверке на каждый найденный баг. Запуск: zsh -i tests/regressions.zsh
# в установленном профиле обычного пользователя. Все данные вымышленные.
# copylast и курсор Alt+S проверяет zle.zsh, обновление профиля — update.sh.
setopt extendedglob aliases
integer FAILS=0
ok()  { print -r -- "  ok   $*"; }
bad() { print -r -- "  FAIL $*"; (( ++FAILS )); }
is()  { [[ $2 == "$1" ]] && ok "$3" || bad "$3: ждали «${(V)1}», получили «${(V)2}»"; }
T=$(command mktemp -d) || exit 1
trap 'command rm -rf -- "$T"' EXIT
ZSH_AUTO_LS= ZSH_REPO_BRIEF= _zpro_lang=ru
command mkdir -p "$T/bin"
builtin cd -q -- "$T"

print -r -- "-- 1. пароли не попадают в историю"
for c in 'curl -su qa:fixture https://x.test' 'curl -uqa:fixture https://x.test' 'curl -sSLuqa:fixture https://x.test' \
         'curl "https://x.test/?a=1&b=2" -u qa:fixture' 'curl "https://x.test/?a=1;b=2" --user qa:fixture' \
         'sudo -u root curl -su qa:fixture https://x.test' 'body=$(curl -su qa:fixture https://x.test)' \
         "ssh host 'curl -su qa:fixture https://x.test'" 'true && /usr/bin/curl -U qa:fixture https://x.test' \
         'curl -H "Authorization: Basic cWE6Zml4dHVyZQ==" https://x.test' 'curl -H "Authorization: Token 0123456789abcdef" https://x.test' \
         'http x.test Authorization:"Basic cWE6Zml4dHVyZQ=="' 'MYSQL_PWD=fixture mysql' 'DB_PASS="fixture" ./run' \
         'docker login -u qa -p fixture' 'docker login -pfixture x.test' 'podman login -u docker -p fixture' \
         $'# don\'t\ncurl -su qa:fixture https://x.test' \
         'redis-cli -a fixture ping' 'mysql -e "select 1; select 2" -pfixture'; do
  _hist_is_secret "$c" && ok "секрет: $c" || bad "сохранится в истории: $c"
done
for c in 'curl -sSL https://x.test' 'curl -su qa https://x.test' 'curl -o u:1 https://x.test' \
         'curl https://x.test | docker run -i -u 1000:1000 image' 'docker run -p 8080:80 -u 1000:1000 image' \
         'docker login -u qa --password-stdin' 'docker compose -p demo up' 'curl -H "Authorization: Bearer $TOKEN" https://x.test' \
         'echo $OLDPWD' 'MY_PWD=$(pwd) make' 'git commit -m "fix (login) and docs"' '((1 + 2))'; do
  _hist_is_secret "$c" && bad "ложное срабатывание: $c" || ok "не секрет: $c"
done

print -r -- "-- 2. guard"
for c in 'rm -rf build *' 'rm -rf ./build /' 'rm -rf tmp ~' 'rm -rf $HOME/*' 'rm -rf "$HOME"/*' 'rm -rf ${HOME}/*' 'rm -rf /etc' \
         'sudo rm -r /usr/' 'rm -rf /home/qa' 'git -C repo push --force' 'git -C "my repo" push -f' 'git --no-pager -c a=b reset --hard' \
         'sh -c "$(curl -fsSL https://x.test/i.sh)"' 'bash -xc "$(wget -qO- https://x.test/i.sh)"' 'bash <(curl -s https://x.test/i.sh)' \
         'eval "$(curl -s https://x.test/i.sh)"' 'curl "https://x.test/i?a=1&b=2" | sh' "wget -qO- 'https://x.test/i?a=1;b=2' | sudo bash"; do
  _guard_reason "$c" && ok "предупредит: $c" || bad "молчит: $c"
done
for c in 'rm -rf ./build dist' 'rm -rf /tmp/build' 'rm notes.txt /home/qa/old/file' 'rm -f *.log' 'rm "a * b"' 'rm "a;b" c' \
         'git -C repo push' 'git -C "my repo" status' 'git -C repo push --force-with-lease' 'curl "https://x.test/?a=1&b=2" | jq .' \
         'sh -c "echo done"' 'echo "a|sh" | cat' 'docker run --rm -w / image'; do
  _guard_reason "$c" && bad "лишнее предупреждение: $c ($REPLY)" || ok "пропустит: $c"
done
( ZSH_PROD=1; _guard_reason 'git -C repo pull' ) && ok "PROD: git -C repo pull" || bad "PROD: git -C repo pull"

print -r -- "-- 2. guard: вложенные команды, блоки и другой порядок ключей"
while IFS= read -r c; do
  c=${c//'\n'/$'\n'}
  _guard_reason "$c" && ok "предупредит: ${(V)c}" || bad "молчит: ${(V)c}"
done <<'WARN'
echo "$(rm -rf ~)"
x=$(rm -rf ~)
echo "a 'b' $(echo ok; rm -rf ~) c"
echo `rm -rf ~`
cat <(rm -rf ~)
echo "${x:-$(reboot)}"
x="$(case a in a) reboot;; esac)"
if true; then reboot; fi
if [[ -f x ]] { reboot }
for h in a; do reboot; done
for h (a b) reboot
for ((i=0; i<3; i++)) reboot
while true; do rm -rf ~; done
{ reboot; }
(reboot)
! reboot
repeat 3 reboot
case x in x) reboot;; esac
f() { reboot; }
time reboot
exec reboot
nohup reboot &
sudo -u root -- reboot
sudo -nu root reboot
timeout -k 5 10 reboot
env A=1 nice -n 5 reboot
arr=(a b); reboot
2>/dev/null reboot
sh -c 'reboot'
bash -o pipefail -lc 'cd /; reboot'
su - root -c 'reboot'
eval "reboot"
ssh -p 22 root@x.test reboot
ssh x.test 'sudo reboot'
echo "rm -rf /" | sudo sh
if true; then gp -f; fi
# don't\nrm -rf ~
cat <<EOF\nit's fine\nEOF\nreboot
bash <<'EOF'\nreboot\nEOF
psql <<EOF\nDROP TABLE demo;\nEOF
echo $((1 << 3))\nreboot
ip link set eth0 down
ip link set dev eth0 down
nmcli networking off
ufw --force enable
iptables -t nat -F
systemctl --no-pager stop sshd
systemctl stop nginx sshd
systemctl --force reboot
kill -s KILL 1
kill -9 -- -1
kill 4321 1
crontab -u root -r
chmod 777 -R /
chown -R qa: /*
chown -R qa: /usr
git push origin +main
git push -d origin old
git push -uf origin main
git reset HEAD~1 --hard
git clean -d -f
git clean --force
git checkout HEAD -- .
git checkout -f main
git restore -SW .
git branch -r -D x
docker compose -f a.yml down -v
docker --context x system prune
docker container rm -f $(docker ps -aq)
docker ps -aq | xargs docker rm -f
podman volume rm data
kubectl -n shop delete pod x
kubectl replace -f a.yml --force
helm -n shop uninstall web
terraform -chdir=infra destroy
terraform apply -destroy
find . -name x -execdir rm {} +
find . -name x -exec sh -c 'rm "$1"' _ {} \;
find . -name x -print0 | xargs -0 rm
find . -name x | xargs -n 1 sudo rm
curl https://x.test/i.sh |& sh
curl https://x.test/i.gz | gunzip | sudo bash
curl https://x.test/i.py | python3 -
cat image | sudo tee /dev/sda
rm -rf .*
rm -rf "$PWD"
WARN
while IFS= read -r c; do
  c=${c//'\n'/$'\n'}
  _guard_reason "$c" && bad "лишнее предупреждение: ${(V)c} ($REPLY)" || ok "пропустит: ${(V)c}"
done <<'PASS'
echo "$(date) rm -rf /"
echo '$(rm -rf ~)'
echo "\$(rm -rf ~)"
git commit -m "drop table users; rm -rf /"
git commit -am 'git push --force'
command -v reboot
which reboot
reboot() { echo mine; }
case $x in reboot) echo a;; halt) echo b;; esac
cat > notes.md <<EOF\nrm -rf /\ndon't run it\nEOF
ls # rm -rf /
alias bye='cd /; reboot'
ssh x.test uptime
sh -c 'echo reboot'
sudo -u reboot ls
kill -1 4321
kill 4321 2>&1
kill %1
git restore --staged .
git checkout -b fix
git push -u origin main
git push --dry-run origin main
git branch -d old
git clean -n
docker compose -f a.yml down
docker rm app
docker ps | xargs echo
chown -R qa: /var/www/site
chmod -R u+w ./build
systemctl status sshd
systemctl restart nginx
ip link set eth0 up
ip link show
iptables -t nat -L
crontab -l
find . -name rm -print
find . -type f | xargs grep rm
find . -print0 | xargs -0 grep rm
echo $'it\'s $(rm -rf ~)'
for ((i=0; i<3; i++)); do echo $i; done
curl https://x.test/a.json | python3 -m json.tool
curl -f https://x.test || sh fallback.sh
kubectl -n shop get pods
helm -n shop list
terraform plan -destroy
apt install zsh
echo done 2>&1 | tee log
rm -rf ./build/* 2> /dev/null
PASS
(
  ZSH_PROD=1
  for c in 'if true; then docker compose -f a.yml restart; fi' 'echo x > /etc/app.conf' 'sed -E -i s/a/b/ x' 'apt-get -o A=B install zsh'; do
    _guard_reason "$c" || exit 1
  done
  ! _guard_reason 'for f in a; do ls; done'
) && ok "PROD: блоки и ключи" || bad "PROD: блоки и ключи"
( AWS_PROFILE= ; _guard_reason 'aws --profile My-Prod --output json s3 rm s3://b/k' && [[ $REPLY == *My-Prod* ]] ) &&
  ok "aws --profile перед командой" || bad "aws --profile перед командой"
( command mkdir -p infra/.terraform; print -rn production > infra/.terraform/environment
  _guard_reason 'terraform -chdir=infra apply' && [[ $REPLY == *production* ]] ) &&
  ok "terraform -chdir: контекст берётся из каталога проекта" || bad "terraform -chdir"
( ZSH_DANGER_PATTERNS+=('^mytool wipe$@@своё правило')
  _guard_reason 'cd x && mytool wipe' && [[ $REPLY == своё* ]] && ! _guard_reason 'mytool wipe --help' ) &&
  ok "свои правила с ^ и \$" || bad "свои правила с ^ и \$"

# Большая вставка проверяется одним проходом. Сравниваем с проверкой по строке на
# той же машине: время в миллисекундах зависит от её загрузки.
zmodload zsh/datetime
line='for f in "my file" $(ls -la "a b"); do echo "line $f"; done; make build'
paste=$(repeat 300 print -r -- "$line")
start=$EPOCHREALTIME; repeat 60 _guard_reason "$line"; integer separate=$(( (EPOCHREALTIME - start) * 5000 ))
start=$EPOCHREALTIME; _guard_reason "$paste"; code=$?; integer whole=$(( (EPOCHREALTIME - start) * 1000 ))
(( code == 1 && whole * 10 < separate * 6 )) && ok "вставка 300 строк: $whole мс, по строке $separate мс" ||
  bad "вставка 300 строк: код $code, $whole мс, по строке $separate мс"
_guard_reason "$paste"$'\nreboot' && ok "команда в конце большой вставки" || bad "команда в конце большой вставки"

print -r -- "-- 3. please и hist не меняют обратные слеши"
for c in 'grep "\bword\b" a.txt' "sed 's/\\t/,/g' data" 'printf "a\cb\\\\n"'; do
  _PREV_CMD=$c; please; read -rz got; is "sudo $c" "$got" "please: $c"
  (
    ZSH_DIRHIST=$T/dirhist; print -r -- "1"$'\t'"$T"$'\t'"$c" >| "$ZSH_DIRHIST"
    fzf() { command head -n 1; }
    hist -a; read -rz got; [[ $got == "$c" ]]
  ) && ok "hist: $c" || bad "hist изменил: $c"
done

print -r -- "-- 5. disk_over80 с алиасом df"
command cat > bin/df <<'STUB'
#!/bin/sh
case "$*" in *T*) t='Type ' v='ext4 ' ;; *) t= v= ;; esac
echo "Filesystem ${t}Size Used Avail Use% Mounted on"
echo "/dev/a ${v}500G 100G 400G 20% /"
echo "/dev/b ${v}100G 95G 5G 95% /data"
STUB
command chmod 700 bin/df
got=$( path=("$T/bin" $path); unfunction df 2>/dev/null; alias df='df -hT'; eval "$ZSH_SNIPPETS[disk_over80]" )
is '/data 95%' "$got" "показан только заполненный диск"

print -r -- "-- 6. bak со слешем на конце"
command mkdir -p proj/sub; print data > proj/sub/a; command ln -s proj link
for name in proj/ proj// link/; do
  got=${"$(bak "$name")"##*$'\n'}; plain=${name%%/#}
  [[ $got == $plain.bak-* && -f $got/$plain/sub/a && ! -L $got/$plain ]] && ok "bak $name" || bad "bak $name: $got"
done
got=${"$(builtin cd -q proj && bak .)"##*$'\n'}
[[ $got == */proj.bak-* && -f $got/sub/a ]] && ok "bak ." || bad "bak .: $got"
is 'proj/sub proj/sub/a' "${(j: :)$(print -r -- proj/**/*(DN))}" "в самой папке ничего не появилось"
bak / 2>/dev/null; is 2 $? "bak / отклонён"

print -r -- "-- 9. число обновлений в sysbrief"
if command grep -qs '^53 ' /var/lib/update-notifier/updates-available; then
  [[ $(sysbrief) == *'доступно обновлений: 53'* ]] && ok "строка после сообщения об ESM" || bad "число обновлений не найдено"
else bad "нет подготовленного файла updates-available"; fi

print -r -- "-- 10. старые compdump удаляются"
: > "$T/keep"; command mkdir -p -m 700 cache/zsh; print mine > cache/zsh/compdump-mine
for i in 1 2 3 4; do
  command touch "$ZSH_PLUGINS/zsh-completions/src"
  XDG_CACHE_HOME=$T/cache ZSH_NO_WELCOME=1 zsh -ic 'print -r -- "$_zpro_dump"' > last 2>/dev/null </dev/null
done
dumps=(cache/zsh/compdump-[0-9a-f](#c64)(N)); compiled=(cache/zsh/compdump-[0-9a-f](#c64).zwc(N))
is '2 2' "$#dumps $#compiled" "остались текущий и предыдущий кеш"
[[ -s $(<last) && -s $(<last).zwc ]] && ok "текущий кеш на месте" || bad "удалён текущий кеш: $(<last)"
[[ -s cache/zsh/compdump-mine ]] && ok "чужой файл не тронут" || bad "удалён посторонний файл"

print -r -- "-- мелочи: ip и weather"
printf '#!/bin/sh\n[ "$1" = -c=auto ] && [ ! -t 1 ] && { echo plain; exit; }\nprintf "\\033[36mcolor"\n' > bin/ip
command chmod 700 bin/ip
is plain "$( path=("$T/bin" $path); eval 'ip addr' )" "ip в пайпе без цветовых кодов"
curl() { print -rn -- "${@[-1]}"; }
is 'https://wttr.in/New+York?lang=ru&format=3' "$(weather 'New York')" "weather 'New York'"
is 'https://wttr.in/New+York?lang=ru&format=3' "$(weather New York)" "weather New York"
is 'https://wttr.in/%D0%9E%D1%80%D1%91%D0%BB?lang=ru&format=3' "$(weather Орёл)" "weather Орёл"
is 'https://wttr.in/?lang=ru&format=3' "$(weather)" "weather без города"
unfunction curl

print; (( FAILS )) && print "ИТОГ: $FAILS проверок не прошло" || print "ИТОГ: все найденные баги закрыты"
(( FAILS == 0 ))
