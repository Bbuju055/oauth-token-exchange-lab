module token_exchange

/*
  OAuth 2.0 Token Exchange (RFC 8693) with a STEERABLE CLIENT, in Alloy 6.
  I use Alloy to check the authorization rules in small examples.
  A run looks for an instance. A check looks for a counterexample.
  The last number on each command is what I expect to find.
  The scope limits the search, even when a check passes.

  Open in the Alloy 6 GUI, press Execute -> Execute All, then click any
  counterexample to see the attack drawn as a diagram.
*/

---------------------------------------------------------------- world

sig User {}
sig Scope {}
sig Resource {}

sig Client {
  allowedAud: set Resource        -- admin exchange policy (honest admin)
}

-- User consent: user grantUser lets grantClient act with grantScope.
sig Grant {
  grantUser:   one User,
  grantClient: one Client,
  grantScope:  one Scope
}

abstract sig Token {
  tokUser:  one User,
  tokScope: one Scope
}

sig SubjectToken extends Token {
  issuedTo:  one Client,
  fromGrant: one Grant
}

sig AccessToken extends Token {
  holder: one Client,
  aud:    one Resource
}

-- Bearer tokens that leaked (logs, browser storage, an upstream bug).
sig Leaked in SubjectToken {}

-- A token-exchange request, signed with the caller's key.
sig Request {
  caller:   one Client,
  subject:  one SubjectToken,
  reqAud:   one Resource,         -- steered: unconstrained
  reqScope: one Scope             -- steered: unconstrained
}

-- The STS accepted a request and minted a token.
sig Exchange {
  req:    one Request,
  issued: one AccessToken
}

-- A resource server accepted a token.
sig Accept {
  rs:  one Resource,
  tok: one AccessToken
}

--------------------------------------------------- protocol mechanics

fact SubjectTokensComeFromGrants {
  all t: SubjectToken |
    t.tokUser  = t.fromGrant.grantUser  and
    t.issuedTo = t.fromGrant.grantClient and
    t.tokScope = t.fromGrant.grantScope
}

-- I assume the STS mints all access tokens, one per
-- exchange, and it issues exactly what was requested. Whether the request
-- was acceptable is decided by the variant's checks, below.
fact OnlyTheStsMintsAccessTokens {
  all t: AccessToken | one issued.t
  all r: Request     | lone req.r
  all e: Exchange {
    e.issued.tokUser  = e.req.subject.tokUser
    e.issued.holder   = e.req.caller
    e.issued.aud      = e.req.reqAud
    e.issued.tokScope = e.req.reqScope
  }
}

-- I assume the caller is authentic. It can ask for any audience and scope, and
-- either a subject token it holds or one the attacker knows (leaked).
fact SteerableClient {
  all r: Request | r.subject.issuedTo = r.caller or r.subject in Leaked
}

fact ResourceServerChecksAudience {
  all a: Accept | a.tok.aud = a.rs
}

------------------------------------------------------- STS checks

pred ScopeCheck {   -- don't issue more than the subject token carries
  all e: Exchange | e.req.reqScope = e.req.subject.tokScope
}

pred PolicyCheck {  -- only audiences this client may exchange for
  all e: Exchange | e.req.reqAud in e.req.caller.allowedAud
}

pred BindingCheck { -- the subject token must have been issued to the caller
  all e: Exchange | e.req.subject.issuedTo = e.req.caller
}

pred Hardened { ScopeCheck and PolicyCheck and BindingCheck }

------------------------------------------------------- properties
-- Stated against what the attacker can't steer: grants and admin policy.

pred NoEscalation {     -- an accepted scope was granted by that user
  all a: Accept | some g: Grant |
    g.grantUser = a.tok.tokUser and g.grantScope = a.tok.tokScope
}

pred AudWithinPolicy {  -- accepted audience is allowed for the holder
  all a: Accept | a.rs in a.tok.holder.allowedAud
}

pred NoLaundering {     -- the user granted this scope to this client
  all a: Accept | some g: Grant |
    g.grantUser   = a.tok.tokUser  and
    g.grantClient = a.tok.holder   and
    g.grantScope  = a.tok.tokScope
}

--------------------------------------------------------- commands

-- Sanity: can the hardened service accept a request without a leak?
run Executable { Hardened and some Accept and no Leaked } for 4 expect 1

-- Hardened STS: check all three properties, allowing leaked tokens.
check Hardened_NoEscalation    { Hardened implies NoEscalation }    for 6 expect 0
check Hardened_AudWithinPolicy { Hardened implies AudWithinPolicy } for 6 expect 0
check Hardened_NoLaundering    { Hardened implies NoLaundering }    for 6 expect 0

-- NAIVE_SCOPE: escalation by steering alone (no leaks needed).
check NaiveScope_NoEscalation {
  (PolicyCheck and BindingCheck and no Leaked) implies NoEscalation
} for 6 expect 1
check NaiveScope_AudWithinPolicy {
  (PolicyCheck and BindingCheck) implies AudWithinPolicy
} for 6 expect 0

-- NAIVE_AUD: out-of-policy audience by steering alone.
check NaiveAud_AudWithinPolicy {
  (ScopeCheck and BindingCheck and no Leaked) implies AudWithinPolicy
} for 6 expect 1
check NaiveAud_NoEscalation {
  (ScopeCheck and BindingCheck) implies NoEscalation
} for 6 expect 0

-- NAIVE_BINDING: repeat the check with leaked tokens ruled out.
check NaiveBinding_NoLaundering {
  (ScopeCheck and PolicyCheck) implies NoLaundering
} for 6 expect 1
check NaiveBinding_NoLaundering_WithoutLeaks {
  (ScopeCheck and PolicyCheck and no Leaked) implies NoLaundering
} for 6 expect 0
check NaiveBinding_NoEscalation {
  (ScopeCheck and PolicyCheck) implies NoEscalation
} for 6 expect 0
