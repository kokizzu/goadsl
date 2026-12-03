.PHONY: repo-state repo-fetch repo-pull repo-stage repo-review repo-commit repo-push

repo-state:
	node scripts/repo.mjs state

repo-fetch:
	node scripts/repo.mjs fetch

repo-pull:
	node scripts/repo.mjs pull

repo-stage:
	node scripts/repo.mjs stage $(PATHS)

repo-review:
	node scripts/repo.mjs review

repo-commit:
	node scripts/repo.mjs commit "$(MESSAGE)"

repo-push:
	node scripts/repo.mjs push
