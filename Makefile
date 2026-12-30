# make app     build Steam Shell, put it into /Applications and open it
# make test    run the tests
# make sample  open it with made-up games
# make key     once: the key that signs the updates

.PHONY: app test sample key

app test sample key:
	@bash mac/update.sh $@
