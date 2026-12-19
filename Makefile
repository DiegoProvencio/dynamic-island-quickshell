.PHONY: check lint test doctor shaders sounds install uninstall

check: lint
	bash -n install.sh scripts/*.sh tests/*.sh
	python3 -I -c "import ast; [ast.parse(open(f).read()) for f in ('scripts/lyrics.py', 'scripts/cover.py', 'scripts/earbuds.py', 'scripts/gcal.py', 'assets/sounds/timer.py')]"
	git diff --check

lint:
	tests/lint-qml.sh

test: check
	tests/test-earbud-island-watch.sh
	tests/test-earbuds.sh
	tests/test-install.sh
	bash tests/test-cover.sh
	tests/test-album-color.sh
	tests/test-lyrics.sh
	bash tests/test-gcal.sh
	tests/test-player-position.sh
	tests/test-quick-toggles.sh
	tests/test-wallpaper.sh
	tests/test-shaders.sh
	tests/test-i18n.sh
	tests/test-qml.sh

# The compiled shaders are committed: only changing one needs qsb
# (qt6-shadertools).
shaders:
	qsb=$$(tests/qt-tool.sh qsb) && cd assets/shaders && for shader in *.frag *.vert; do \
		"$$qsb" --glsl "100 es,120,150,300 es" -o $$shader.qsb $$shader || exit 1; \
	done && sha256sum *.frag *.vert > sources.sha256 && \
	printf '%s\n' '.pragma library' '' \
		'// Written by `make shaders`. Qt keeps the shaders it has loaded for as long as' \
		'// the island runs, reloads included: a new version needs a new address.' \
		"var version = \"$$(sha256sum sources.sha256 | cut -c1-8)\"" '' \
		'function url(folder, name) { return "file://" + folder + "/assets/shaders/" + name + ".qsb?v=" + version }' \
		> ../../qml/shaders.js

# The sound is committed too: only changing it needs ffmpeg.
sounds:
	python3 -I assets/sounds/timer.py

doctor:
	tests/doctor.sh

# Links this folder where Quickshell looks for it; see install.sh.
install:
	./install.sh

uninstall:
	./install.sh --uninstall
