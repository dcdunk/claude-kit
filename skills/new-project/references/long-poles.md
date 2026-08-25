# Long poles catalog

A long pole is any track where **the wait is controlled by someone outside the project**: an
approval, a review, an enrollment, a provisioning queue, a propagation delay. They are rarely
technically hard. They are slow, and they block *shipping* rather than *coding*, which is why
they get discovered late and cause slipped launches.

Rule: start every applicable one on day one, in parallel with build work, even when the code
that needs it is weeks away.

**This is a menu, not a checklist.** Read only the sections matching this project's surfaces
and distribution channel, and ignore the rest. A web-only tool has no business carrying rows
about app-store review, and a solo weekend project has no business carrying rows about
procurement. Copying the whole catalog into a plan is how a kickoff becomes theater.

**On durations:** the ranges below are order-of-magnitude planning figures, not commitments.
Review times, enrollment queues, and approval SLAs change without notice and vary by account
history, entity type, and region. Verify the current figure for anything on your critical path
rather than trusting this file. Where a number matters, say where you got it.

**On coverage:** the platform and regulatory sections lean toward the US and toward the two
dominant mobile stores, because that is where the best-documented gotchas are. If you are
shipping elsewhere or under a different regime, treat these as the *shape* of the problem
(who waits on whom, what triggers the delay) and find the local equivalent.

---

## Mobile (iOS)

| Track | Gated by | Typical shape | Blocks |
|---|---|---|---|
| Apple Developer Program enrollment | Apple review of identity/entity | Days for individuals; longer for orgs needing a D-U-N-S number | Everything: signing, TestFlight, release |
| D-U-N-S number | Dun & Bradstreet | Organization accounts only, not individuals. Often the single slowest item in an org's first mobile launch | Developer Program enrollment |
| Certificates, identifiers, provisioning profiles | Self-service, but fiddly | Hours, plus rework when misconfigured | Any device build |
| TestFlight external testing | Apple beta review | Shorter than full review, still a queue | External testers |
| App Store review, first submission | Apple review | First submission is the risky one; rejections restart the clock | Public release |
| App-specific entitlements (HealthKit, background modes, push, in-app purchase) | Apple, case by case | Some need written justification and can be refused | The feature that needs them |
| Push notification setup (APNs keys) | Self-service | Hours | Any push feature |

Notes: budget for **at least one rejection** on first submission. Privacy nutrition labels and
account-deletion requirements have blocked releases for teams that treated them as paperwork.

## Mobile (Android)

| Track | Gated by | Typical shape | Blocks |
|---|---|---|---|
| Play Console account | Google, one-time fee | Days | Any distribution |
| App signing / Play App Signing enrollment | Self-service | Hours | Release builds |
| Play review | Google review | Usually faster than Apple; new accounts get more scrutiny | Release |
| Sensitive permissions declarations | Google review | Requires written justification | The feature needing them |

## Web, domains, email

| Track | Gated by | Typical shape | Blocks |
|---|---|---|---|
| Domain registration | Registrar | Minutes, unless the name needs to be bought from a holder | Everything user-facing |
| DNS propagation | TTLs and resolvers | Minutes to a day | Any cutover |
| TLS certificate issuance | CA, usually automated | Minutes; longer for wildcard or EV | HTTPS |
| Email sender verification (SPF, DKIM, DMARC) | DNS plus the sending provider | Hours to days, plus a reputation warm-up | Any transactional email |
| Email sending reputation warm-up | The receiving world | Weeks, not days | Reliable delivery at volume |

Note: transactional email is the most commonly underestimated item here. Deliverability is a
reputation problem, and reputation takes calendar time you cannot compress.

## Cloud and accounts

| Track | Gated by | Typical shape | Blocks |
|---|---|---|---|
| Cloud account creation and billing setup | Provider, plus your finance owner | Hours to days | Any hosted environment |
| Quota and limit increases (GPUs, IPs, instance types, send rates) | Provider support ticket | Days, sometimes refused | Scale, sometimes launch |
| Organization or workspace creation in a company | Internal IT or admin | Days to weeks, depends on the org | Repo home, SSO, everything downstream |
| Repo plan tier upgrade | Whoever owns billing | Fast once approved; the approval is the wait | Branch protection, environment gates, CI minutes |
| SSO / SAML setup | Internal IT | Days to weeks | Team access |

## Compliance and legal

| Track | Gated by | Typical shape | Blocks |
|---|---|---|---|
| BAA (HIPAA) with each vendor touching PHI | Vendor legal plus yours | Days to weeks per vendor | Handling any real PHI, including in staging |
| SOC 2 (Type I, then Type II) | Auditor, plus an observation window | Months. Type II requires an observation period that cannot be shortened | Enterprise sales, some partnerships |
| PCI scope decisions | Your payment processor's requirements | Design-time, but expensive to retrofit | Handling card data |
| GDPR/CCPA data mapping, DPA with processors | Vendor legal | Days to weeks | Launching in-region |
| Security review or pen test | Internal or external firm | Weeks to schedule, more to remediate | Enterprise deals, some launches |
| Accessibility audit (VPAT) | Auditor | Weeks | Public sector and enterprise procurement |

Note: compliance agreements gate **what your environments are allowed to hold**, which is why
they belong in kickoff and not in a pre-launch checklist.

## Third-party APIs and services

| Track | Gated by | Typical shape | Blocks |
|---|---|---|---|
| Payment processor account verification | Processor's KYC | Days; can require business documents | Taking money |
| Identity or KYC vendor onboarding | Vendor | Days to weeks | Any verified-user feature |
| Messaging (SMS) sender registration, 10DLC or short code | Carriers | Weeks for short codes | Any SMS |
| OAuth app review for a major platform | Platform review | Weeks; scoped access often refused first time | Login-with, or reading user data |
| Data provider contracts | Sales cycle | Weeks | The feature built on that data |
| Model or API rate-limit tier increases | Provider | Days | Production load |

## Procurement and internal

| Track | Gated by | Typical shape | Blocks |
|---|---|---|---|
| Vendor procurement and security questionnaire | Buyer's process | Weeks to months in enterprise | Using the vendor at all |
| Legal review of terms | Legal | Days to weeks | Signing anything |
| Budget approval | Finance | Varies wildly | Paid tiers, cloud spend |

---

## How to use this

1. Read down the sections that match this project's surfaces and distribution channel.
2. For each one that applies, write a row into `DECISIONS.md`: track, who starts it, kick-off
   date (almost always "this week"), and what it blocks.
3. Put the whole set into `PLAN.md` as Slice 0, running in parallel with real work.
4. The test of a good long-pole list is not length. It is whether every row has a named owner
   and a date. A row without those is a note, not a plan.
