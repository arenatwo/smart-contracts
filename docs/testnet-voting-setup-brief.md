# Brief for Pablo — Base Sepolia voting setup (blocking testnet QA)

**TL;DR:** Casting a vote on the testnet dapp fails. Root cause is that the
question isn't configured on-chain. Fixing it needs 3 admin calls — but the
testnet voting contract's admin is a wallet I don't recognize
(`0x9f07…07501`), **not** our shared deployer (`0xbed…`). Need you to confirm
who holds that key before we proceed.

## What's happening

- Testing voting on the Base Sepolia dapp (DEV env).
- `vote()` reverts. The UI shows **"exceeds max transaction gas limit"**, but
  that's a red herring — it's the wallet's max-gas fallback after gas estimation
  fails on a reverting call.
- Simulating the call directly returns the real revert: **`QuestionNotOpen`**
  for the question being voted on:
  - leagueId  `ekic45uudaod9k0480l0ersl`
  - matchId   `zch84ts04pwm3rulfmz21ar8`
  - questionId `Qu93A9pfd4pOfbTpw5GN`

## Why

The question was never configured on-chain for its real Firebase IDs. On the
voting contract `0x3F9f2D7A66ca15D763EEb25D699e976Cd817454D` (Base Sepolia):

| Check | Value |
|---|---|
| `isQuestionOpen` | false |
| `getPricePerVote` | 0 |
| `isOptionEnabled(option 1)` | false |

The voter side is fine (treasury set, token = ATWO, ~2712 test ATWO balance,
1 ATWO allowance). The repo's setup scripts only ever set hardcoded placeholder
IDs (`0/1/2`), so nothing matches the real questions.

## The blocker — admin key

All three setters are `onlyRole(ADMIN_ROLE)`. On this contract, ADMIN_ROLE (plus
DEFAULT_ADMIN / PAUSER / UNPAUSER, all granted at deploy block 36,048,420)
belongs to:

> **`0x9f070eA09bc678Ea64147a6a35B54E7791A07501`** (still holds the role today)

That is **not** our shared deployer `0xbed…`. Looks like testnet was deployed
with a different key.

**Questions for you:**

1. Do you have / recognize the `0x9f07…07501` key? (Your testnet deploy key? a
   CI key?) If we don't control it, we either re-deploy testnet with a key we
   hold, or have whoever owns it grant ADMIN_ROLE to a wallet we control.
2. OK to proceed configuring questions on-chain for testnet QA?
3. Price-per-vote to use for testing (suggest 1 ATWO = `1e18`)? Which options to
   enable? (the dapp sends numeric option ids `1` and `2`.)

## What we'll run once you confirm (per question, real bytes32 IDs)

```
openQuestion(L, M, Q)
setPricePerVote(L, M, Q, 1e18)
setQuestionOptions(L, M, Q, [1, 2], true)
```

## Follow-up (not blocking)

The placeholder setup scripts (`OpenQuestion` / `SetPricePerVote` /
`SetQuestionOptions`) should be replaced by one parameterized
`SetupQuestion.s.sol` that takes league/match/question/price/options via env, so
any question can be opened in a single broadcast. Happy to write it.
