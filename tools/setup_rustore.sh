#!/usr/bin/env bash
# Скачивает плагины RuStore (отзывы, обновления) в addons/ и включает их.
# Запускается на сервере сборки. Пишет, что нашёл, чтобы это было видно в журнале.
set -u
WORK=$(mktemp -d)
mkdir -p addons
for repo in rustore-godot-review-example rustore-godot-appupdate-example; do
  if git clone --depth 1 "https://gitflic.ru/project/rustore/$repo.git" "$WORK/$repo"; then
    echo "== $repo"
    (cd "$WORK/$repo" && find . -maxdepth 6 \( -name '*.aar' -o -name 'plugin.cfg' -o -name '*.gdap' -o -name '*.zip' -o -name '*.gd' \) | head -60)
    while IFS= read -r cfg; do
      dir=$(dirname "$cfg")
      case "$(basename "$dir")" in
        RuStore*) [ -d "addons/$(basename "$dir")" ] || cp -r "$dir" addons/ ;;
      esac
    done < <(find "$WORK/$repo" -name plugin.cfg)
  fi
done

# Старый адрес репозитория библиотек отключён 30.09.2026.
grep -rl 'artifactory-external.vkpartner.ru' addons 2>/dev/null | while read -r f; do
  sed -i 's#https://artifactory-external.vkpartner.ru/artifactory/maven[^"]*#https://nexus-external.rustore.ru/repository/maven-rustore-exposed#g' "$f"
done

enabled=""
for cfg in addons/RuStore*/plugin.cfg; do
  [ -f "$cfg" ] || continue
  enabled="$enabled\"res://$cfg\", "
done
if [ -n "$enabled" ]; then
  printf '\n[editor_plugins]\n\nenabled=PackedStringArray(%s)\n' "${enabled%, }" >> project.godot
  echo "RUSTORE OK: ${enabled%, }"
else
  echo "RUSTORE MISSING: плагины не найдены"
fi
find addons -maxdepth 3 | head -80
