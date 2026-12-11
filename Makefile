.PHONY: check lint test doctor

check: lint
	bash -n scripts/*.sh tests/*.sh
	python3 -I -c "import ast; ast.parse(open('scripts/lyrics.py').read())"
	git diff --check

lint:
	tests/lint-qml.sh

test: check
	tests/test-earbud-island-watch.sh
	tests/test-album-color.sh
	tests/test-lyrics.sh
	tests/test-quick-toggles.sh
	tests/test-qml.sh

doctor:
	tests/doctor.sh
