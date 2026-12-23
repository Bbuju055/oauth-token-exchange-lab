# Design decisions

## 1. Who gets to choose what?

I call the client steerable. Someone else picks the audience, the scope and which available token to send. An AI agent that follows instructions in a document it reads is one example. A service with a request forgery bug is another. The client still signs the request itself.

I kept three things separate.

| What happened | Where I recorded it in Tamarin |
|---|---|
| Someone chose the values the client asked for | `Steered` |
| A subject token got out | `Leaked` |
| The client lost its signing key | `Compromised` |

The last two can happen separately. A copy of a token doesn't give you the client's key. The Alloy model leaves key compromise out altogether.

## 2. Where I started and stopped

I started with a user granting one scope to one client. I skipped the login and consent screens. The token service issues a subject token, which the client can exchange for an access token. The grant can also name a service that may act for the user. The client can then hand its token to that service, which does the exchange.

```
User grants a scope to a client
             |
Client, or a service it handed the token to,
sends the subject token, audience and scope
             |
Token service checks the request and issues an access token
             |
Resource server checks the token and its audience
```

The token service and resource server answer different questions. The resource server can tell that a token is meant for it. The token service has the list of resources the client is allowed to ask for.

### Who may use a subject token?

[RFC 8693](https://www.rfc-editor.org/rfc/rfc8693) leaves the trust model to each deployment. My first rule was that only the client named on the token could exchange it. Then I compared that with the RFC's own example in section 2.3. A resource server receives a user's token and swaps it to call a backend. That token would normally have been issued to a different client, so my rule would refuse it.

Section 4.4 defines `may_act`, a claim that names who may act for the user. The hardened service now accepts the client the token was issued to, or the one `may_act` names. I kept the old rule as `STRICT_BINDING` to show what it costs.

**Cost:** `may_act` is about identity. It can't tell the service who sent the token. See `delegated_token_was_handed_over` below.

## 3. One rule, five runs

With five copies of the exchange rule it would be easy to change two things at once. I kept one rule. It records the three checks every time, and a flag decides which restriction to leave out.

| Flag | What changes |
|---|---|
| `HARDENED` | All three restrictions apply |
| `NAIVE_SCOPE` | The requested scope can differ from the old one |
| `NAIVE_AUD` | The audience can fall outside the client's list |
| `NAIVE_BINDING` | Any caller can use the subject token |
| `STRICT_BINDING` | Only the client it was issued to can use it. `may_act` is ignored |

**Cost:** I see which exchanges can go through. I haven't modelled how the service replies when it refuses one.

## 4. What each Tamarin check means

| Name | What I asked |
|---|---|
| `executable` | Can the resource server accept a token without a leak or a compromised key? |
| `delegation_works` | Can a service exchange another client's token without a leak or a compromised key? |
| `client_auth_survives_steering` | Did this client ask for the same audience and scope earlier, or does the trace record its key being compromised? |
| `rs_accepts_only_minted_tokens` | Was there an earlier exchange for this token, user, client, audience and scope? |
| `no_scope_escalation` | Was a subject token issued for this user and scope, to any client? |
| `audience_within_policy` | Is there a policy entry for this client and resource? |
| `no_token_laundering` | Was a subject token issued for this user and scope to this client, or naming it in `may_act`? |
| `delegated_token_was_handed_over` | If this client used another client's token, did that client hand it over, or was this client's key compromised? |
| `handed_over_unless_leaked` | The same question, allowing for a leaked token |

The last two belong together. The first fails in every version that allows delegation, the hardened one included. The second holds in all five. So a leaked token is the only way it fails in this model.

`no_token_laundering` makes it sound as if every failure means somebody used another client's token. It doesn't. Without the scope check it fails even when the client used its own.

I check `executable` first. If nothing could ever get through, a rule about every accepted token would be very easy to satisfy.

The second check matches the client, audience and scope. It doesn't match the whole request or the particular subject token. The exception for a compromised key looks anywhere in the trace. The scope, audience and laundering checks also ask whether a matching event exists somewhere in the trace. I haven't tested revocation or how long a grant lasts.

## 5. Why use Alloy too?

I wanted a small example I could read. Alloy gives me the clients, grants, requests and tokens together. I assume the caller is genuine and the service issues the access tokens. Alloy doesn't check signatures.

Two commands look for something that should work, with a bound of 4. The hardened service accepts a request, and it accepts a delegated one. A third looks for delegation under the strict rule and finds none with a bound of 6. The other ten look for counterexamples, also with a bound of 6. A bound applies to the top-level kinds of things in the model. Subject tokens and access tokens share the token bound.

The two runs I found most useful were `NaiveBinding_NoLaundering` and `NaiveBinding_NoLaundering_WithoutLeaks`. Same service, same question. Only the second run rules out leaked tokens. The first found an example. The second found none within the bound.

That comparison is about the missing ownership check. It says nothing about the version with the missing scope check. That version can fail the same Tamarin property for a different reason.

## 6. What I would check next

First, binding the subject token to a key its holder has to prove it owns. A leaked copy should then be useless, and `delegated_token_was_handed_over` should hold.

After that, a token that allows both reading and writing. A request for just reading ought to work. My equality check can't express that difference yet.
