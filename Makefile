.PHONY: test probe icon build install run

test:
	swift test

probe:
	swift run mote-probe

icon:
	sh Scripts/build-icon.sh

build:
	sh Scripts/build-app.sh

install:
	sh Scripts/build-app.sh --install

run:
	sh Scripts/build-app.sh --open
