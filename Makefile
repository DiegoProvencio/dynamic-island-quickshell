.PHONY: check test

check:
	bash -n earbud-island-watch.sh album-color.sh matugen-palette.sh quick-toggles.sh tests/*.sh
	python3 -I -c "import ast; ast.parse(open('lyrics.py').read())"
	git diff --check

test: check
	tests/test-earbud-island-watch.sh
	tests/test-album-color.sh
	tests/test-lyrics.sh
	tests/test-quick-toggles.sh
