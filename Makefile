# make app     build Steam Shell, put it into /Applications and open it
# make test    run the tests
# make sample  open it with made-up games

.PHONY: app test sample

app test sample:
	@bash mac/update.sh $@
