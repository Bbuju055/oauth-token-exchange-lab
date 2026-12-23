# What can a trusted OAuth client be talked into asking for?

An AI agent reads a web page with instructions hidden in it. It then asks your token service for access you never approved. The request is signed with the agent's own key, and the signature is valid.

What should the token service check?

I modelled OAuth token exchange ([RFC 8693](https://www.rfc-editor.org/rfc/rfc8693)) in Tamarin and Alloy with a client that keeps its key but lets an attacker choose what it asks for. Then I removed one check at a time at the token service. The model covers any client that can be steered, not only AI agents.

> **Scope:** a symbolic model of the exchange, not a test of a live OAuth service.

## Results

| Token service | Can another service act for the user? | What an attacker gets |
|---|---|---|
| All three checks, with `may_act` | Yes | Nothing beyond what was granted, but see finding 2 |
| No scope check | Yes | A scope the user never granted |
| No audience check | Yes | A token for a service this client may not call |
| No check on who may use the token | Yes | Another client's token, swapped through this one |
| Only the original client may use the token | **No** | Nothing beyond what was granted |

All [45 Tamarin results](docs/results/tamarin.txt) and [13 Alloy results](docs/results/alloy.txt) match what I [predicted](scripts/expected.tsv).

## What I found

1. **A valid signature says nothing about consent.** "Did this client really ask for this?" holds in every version, including the ones that hand out access nobody granted.
2. **`may_act` says who may use a token, not who sent it.** Even with every check on, a leaked token that names a service still works through that service. With leaks ruled out, the problem disappears. A signed request doesn't close this gap. Binding the token to the client that holds it, with [DPoP](https://www.rfc-editor.org/rfc/rfc9449) or [mutual TLS](https://www.rfc-editor.org/rfc/rfc8705), is what I would test next.
3. **The strictest rule breaks the main use case.** My first version only accepted a token from the client it was issued to. That is safe, but it rejects the RFC's own example, where a service swaps a caller's token to reach a backend. `may_act` allows the swap without opening it to everyone.
4. **The wrong audience has to be caught at issue.** Without the audience check, the resource server gets a token correctly addressed to it and accepts it. It can't tell that this client should never have had it.
5. **One missing check can fail two properties.** Without the scope check, the laundering property fails too, even when the client used its own token. If nobody was granted `write`, this client wasn't either. A failed property isn't a diagnosis. I had to read the counterexample.

## What to check in a real token service

- Limit the requested scope to what the subject token carries.
- Keep a list of audiences for each client, and check it when issuing.
- Accept a subject token only from the client it was issued to, or one it names in `may_act`.
- For anything high impact, ask the user again. A steered client can still do everything it's allowed to do, and those requests look normal.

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

A missing results file, a tool that fails or an unfinished proof counts as a failure, never as a pass. The tests cover each case.

## How it works

| Part | Job |
|---|---|
| [Tamarin](model/token_exchange.spthy) | Follows the request from the user's grant to the resource server, against an attacker who controls the network and the client's requests |
| [Alloy](model/token_exchange.als) | Searches small examples of the authorization rules, and draws the ones that fail |
| [Expected results](scripts/expected.tsv) | What I expected each of the nine Tamarin checks to do in each of the five versions |
| [Design decisions](docs/design-notes.md) | What I assumed, what each check means and where the model stops |
| [Running one model](docs/running.md) | Individual runs, versions and troubleshooting |

## What this doesn't show

- **More or less access.** A scope is a single name. The model knows `read` and `write` are different, but not that one is broader.
- **Time.** There is no expiry, revocation or replay limit.
- **Other ways to authorize a swap.** Some services check that the subject token's audience is the caller. I modelled `may_act` only, and I don't model `actor_token` or the `act` claim.

## New to OAuth?

[The badge and the note](docs/explainer.html) tells the same story with pictures. Download the file and open it in a browser. It works offline.

## Next

- [ ] Bind tokens to the client that holds them, and see whether finding 2 goes away
- [ ] Try a token with several scopes, so I can ask whether the new one has more than the old one
- [ ] Follow a request through two exchanges
- [ ] Add expiry and see what changes when a token is used twice
