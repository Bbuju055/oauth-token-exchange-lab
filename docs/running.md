# Running one model

The [README](../README.md#run-it) runs both models. I use the shorter commands below when I'm changing just one of them.

## Docker

Build the image once from the project folder. Build it again after changing a model or script. The image includes both.

```
docker build --platform linux/amd64 -t oauth-token-exchange-lab .
```

To run the nine Tamarin checks for the hardened service only, use

```
docker run --rm --platform linux/amd64 --network none -v "$PWD/results:/work/results" oauth-token-exchange-lab tamarin HARDENED
```

Leave off `HARDENED` for all five versions. Replace `tamarin HARDENED` with `alloy` for Alloy alone.

The image uses Ubuntu 24.04, Tamarin 1.12.0, Maude 3.5.1, Alloy 6.2.0 and Java 17. The build checks the three downloaded archives against the SHA-256 values in the scripts. The checks themselves can run without a network connection.

On ARM the Docker engine needs to be able to run linux/amd64 images. If Docker can't share the project folder, leave off the volume mount to see the results in the terminal. That run won't keep the logs.

## A clean x86-64 Ubuntu 24.04 VM

The installer adds packages and installs Maude and Tamarin under `/opt` and `/usr/local`. It stops if those targets already exist.

```
sudo bash scripts/install_ubuntu.sh
bash scripts/run_all.sh
bash scripts/run_alloy.sh
```

For Alloy alone you need Python 3.10 or later, curl and Java 17. The first run downloads the jar into `tools/`. If Java is elsewhere, set `JAVA` to its full path.

## Reading the results

| File | What I look for |
|---|---|
| `results/wellformedness.txt` | Did Tamarin load the theory? This first pass doesn't run the proofs |
| `results/summary.txt` | Nine results per version in the last Tamarin run |
| `results/HARDENED.txt` | Full output for that version |
| `results/alloy/summary.txt` | One line per Alloy command |
| `results/alloy/<name>/receipt.json` | The command and bound Alloy actually used |

`verified` for `executable` and `delegation_works` means Tamarin found a run where it happens. For the other seven checks it means the property held in the symbolic model. `falsified` means Tamarin found a counterexample.

Alloy's first three commands use `run`. There, `SAT` means it found an example. For a `check`, `SAT` means it found a counterexample. `UNSAT` means it didn't find one within the bound.

To see the small examples, open `model/token_exchange.als` in Alloy 6.2.0 and run the commands. To inspect a Tamarin proof on the VM, run `bash scripts/interactive.sh HARDENED` and open the local address it prints.

## If it stops

- **A timeout.** Each proof run or Alloy command gets 1,800 seconds. Try `TIMEOUT=3600 bash scripts/run_all.sh HARDENED` for a longer local run.
- **A missing result.** Read the log for that version. An incomplete proof doesn't count as a pass or a counterexample.
- **An unexpected result.** Check the property and the example before changing the expectation. Tamarin's expectations are in `scripts/expected.tsv`. Alloy's are on the commands in the model.
- **A checksum mismatch.** Check the file and the version before running it. The scripts won't run a jar that doesn't match.

The [saved Tamarin results](results/tamarin.txt) and [saved Alloy results](results/alloy.txt) are separate from the working logs. Running the lab doesn't overwrite them.
