.PHONY: build app run install clean

build:
	swift build

app:
	./scripts/build-app.sh

run: app
	open build/Flick.app

install: app
	rm -rf /Applications/Flick.app
	cp -R build/Flick.app /Applications/Flick.app
	open /Applications/Flick.app

clean:
	rm -rf .build build
