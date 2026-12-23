# Design decisions

## 1. Who gets to choose what?

I call the client steerable. Someone else picks the audience, the scope and which available token to send. The client still signs the request itself.

I kept three things separate.

| What happened | Where I recorded it in Tamarin |
|---|---|
| Someone chose the values the client asked for | `Steered` |
| A subject token got out | `Leaked` |
| The client lost its signing key | `Compromised` |

The last two can happen separately. A copy of a token doesn't give you the client's key. The Alloy model leaves key compromise out altogether.

## 2. Where I started and stopped

I started with a user granting one scope to one client. I skipped the login and consent screens. The token service issues a subject token, which the client can exchange for an access token.

```
User grants a scope to a client
             |
Client sends the subject token, audience and scope
             |
Token service checks the request and issues an access token
             |
Resource server checks the token and its audience
```

The token service and resource server answer different questions. The resource server can tell that a token is meant for it. The token service has the list of resources the client is allowed to ask for.

I used [OAuth token exchange](https://www.rfc-editor.org/rfc/rfc8693) as the starting point. Requiring the subject token to belong to the caller is a policy I chose for this lab. A service that deliberately lets one client act for another would need a way to describe that permission.

## 3. One rule, four runs

With four copies of the exchange rule it would be easy to change two things at once. I kept one rule. It records the three checks every time, and a flag decides which restriction to leave out.

| Flag | What changes |
|---|---|
| `HARDENED` | All three restrictions apply |
| `NAIVE_SCOPE` | The requested scope can differ from the old one |
| `NAIVE_AUD` | The audience can fall outside the client's list |
| `NAIVE_BINDING` | The caller can differ from the client named on the subject token |

**Cost:** I see which exchanges can go through. I haven't modelled how the service replies when it refuses one.

## 4. What each Tamarin check means

| Name | What I asked |
|---|---|
| `executable` | Can the resource server accept a token without a leak or a compromised key? |
| `client_auth_survives_steering` | Did this client ask for the same audience and scope earlier, or does the trace record its key being compromised? |
| `rs_accepts_only_minted_tokens` | Was there an earlier exchange for this token, user, client, audience and scope? |
| `no_scope_escalation` | Was a subject token issued for this user and scope, to any client? |
| `audience_within_policy` | Is there a policy entry for this client and resource? |
| `no_token_laundering` | Was a subject token issued for this user and scope to this particular client? |

I check `executable` first. If nothing could ever get through, a rule about every accepted token would be very easy to satisfy.

The second check matches the client, audience and scope. It doesn't match the whole request or the particular subject token. The exception for a compromised key looks anywhere in the trace. The last three checks also ask whether a matching event exists somewhere in the trace. I haven't tested revocation or how long a grant lasts.

## 5. Why use Alloy too?

I wanted a small example I could read. Alloy gives me the clients, grants, requests and tokens together. I assume the caller is genuine and the service issues the access tokens. Alloy doesn't check signatures.

I let the hardened service accept a request first, with a bound of 4. The other ten commands look for counterexamples with a bound of 6. A bound applies to the top-level kinds of things in the model. Subject tokens and access tokens share the token bound.

The two runs I found most useful were `NaiveBinding_NoLaundering` and `NaiveBinding_NoLaundering_WithoutLeaks`. Same service, same question. Only the second run rules out leaked tokens. The first found an example. The second found none within the bound.

That comparison is about the missing ownership check. It says nothing about the version with the missing scope check. That version can fail the same Tamarin property for a different reason.

## 6. What I would check next

I'd start with a token that allows both reading and writing. A request for just reading ought to work. My equality check can't express that difference yet.
