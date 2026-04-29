.PHONY: all swift hook bundle test clean install

all: swift hook bundle

swift:
	cd swift && swift build -c release

hook:
	cd hook && go build -o cb-hook .

bundle: swift hook
	chmod +x bundle/build-app.sh
	bundle/build-app.sh

test:
	cd swift && swift test
	cd hook && go test ./...

clean:
	rm -rf swift/.build hook/cb-hook dist

install: bundle
	rm -rf /Applications/ClaudeBar.app
	cp -R dist/ClaudeBar.app /Applications/
	mkdir -p ~/.claudebar/bin ~/.claudebar/run
	cp hook/cb-hook ~/.claudebar/bin/cb-hook
	chmod +x ~/.claudebar/bin/cb-hook
	@echo "Installed. Launch /Applications/ClaudeBar.app once to install hooks."
