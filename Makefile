.PHONY: test probe build install run

test:
	swift test

probe:
	swift run mote-probe

build:
	sh Scripts/build-app.sh

install:
	sh Scripts/build-app.sh --install

run:
	sh Scripts/build-app.sh --open
