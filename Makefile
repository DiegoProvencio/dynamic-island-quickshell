.PHONY: check lint test doctor shaders

check: lint
	bash -n scripts/*.sh tests/*.sh
	python3 -I -c "import ast; [ast.parse(open(f).read()) for f in ('scripts/lyrics.py', 'scripts/earbuds.py')]"
	git diff --check

lint:
	tests/lint-qml.sh

test: check
	tests/test-earbud-island-watch.sh
	tests/test-earbuds.sh
	tests/test-album-color.sh
	tests/test-lyrics.sh
	tests/test-player-position.sh
	tests/test-quick-toggles.sh
	tests/test-shaders.sh
	tests/test-i18n.sh
	tests/test-qml.sh

# The compiled shaders are committed: only changing one needs qsb
# (qt6-shadertools).
shaders:
	cd assets/shaders && for shader in *.frag *.vert; do \
		/usr/lib/qt6/bin/qsb --glsl "100 es,120,150,300 es" -o $$shader.qsb $$shader || exit 1; \
	done && sha256sum *.frag *.vert > sources.sha256

doctor:
	tests/doctor.sh
