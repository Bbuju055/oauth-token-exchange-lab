# What if someone else chooses what an OAuth client asks for?

> **Work in progress.** I'm learning how to check a security rule with a model. I haven't tested a live OAuth service.

If OAuth is new to you, start with [The badge and the note](docs/explainer.html). Download the file and open it in a browser. It works offline.

A client has a token that lets it read a file. It asks the token service for one that lets it write to the file. The request is signed and the signature checks out.

Who checks that the user ever agreed to let it write?

I wanted to see how much I could change about a request without touching the client's signing key. So I modelled a small part of OAuth token exchange in Tamarin and Alloy. I let someone else choose what the client asks for, then left out one check at a time at the token service.

## What I found

1. **The client really did ask.** My first check was whether the client asked for that audience and scope. It passed in all four versions. When I left out the scope check, the service issued a token for a scope the user had never granted.
2. **The right access can still be for the wrong service.** I kept the scope check and took out the list of services the client could ask for. The resource server got a token addressed to it and accepted it. The mistake had already happened when the token was issued.
3. **It mattered who the old token belonged to.** In one example a client handed in a token issued to another client. I ran the same Alloy check again with no leaked tokens. This time it couldn't find an example within the size I checked.
4. **One mistake failed two checks.** I got a failure for token laundering even with the ownership check switched on. I had to go back and read exactly what I'd asked Tamarin to check.

## Results

| Check I left out at the token service | What failed in Tamarin |
|---|---|
| None | Nothing |
| Does the scope match the old token? | Scope and the grant to this client |
| Is the client allowed to ask for this audience? | Audience |
| Was the old token issued to this client? | The grant to this client |

Why two failures in the second row? Say I never gave anyone permission to write. Then I certainly didn't give **this client** permission to write. Both checks fail, even if the client used its own token.

That last check is called `no_token_laundering` in the model. The name makes it sound as if every failure means somebody used another client's token. It doesn't.

All [24 Tamarin results](docs/results/tamarin.txt) and [11 Alloy results](docs/results/alloy.txt) matched what I expected. Four of the Tamarin results say `falsified`. Those are the four failures in the table.

## Run it

With Docker, run these from the project folder.

```
docker build --platform linux/amd64 -t oauth-token-exchange-lab .
docker run --rm --platform linux/amd64 --network none -v "$PWD/results:/work/results" oauth-token-exchange-lab
```

The first command downloads the tools. The second runs both models offline and writes the logs to `results/`. The Linux binaries are for x86-64, so I use the same platform on Apple Silicon.

To check the scripts themselves you only need Python 3.10 or later.

```
python3 -m unittest
```

I used to get "All results match" even when the file of expected results was missing. That's one of the tests now.

## How it works

| Part | Job |
|---|---|
| [The badge and the note](docs/explainer.html) | A picture of the problem. Open the file in a browser |
| [Tamarin](model/token_exchange.spthy) | Follows the request from the user grant to the resource server |
| [Alloy](model/token_exchange.als) | Checks the authorization rules in small examples |
| [Expected results](scripts/expected.tsv) | What I expected each of the six Tamarin checks to do in each version |
| [Design decisions](docs/design-notes.md) | What I assumed, what I checked and where the examples stop |
| [Running one model](docs/running.md) | Individual runs, versions and troubleshooting |

## What this doesn't show

I used one name for each scope. The model knows that `read` and `write` are different. It has no idea which one gives you more access.

Even with all three checks in place, someone can still get the client to do something it's allowed to do. I can't tell from the signature whether that's what the user wanted.

## Next

- [ ] Try a token with several scopes so I can ask whether the new one has more than the old one
- [ ] Follow a request through two exchanges
- [ ] Add expiry and see what changes when a token is used twice
