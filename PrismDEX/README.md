# PrismDEX

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. PrismDEX implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

PrismDEX enables users to:
- Create trading pairs for any token combination
- Provide liquidity and earn trading fees
- Execute token swaps with slippage protection
- Withdraw liquidity and claim proportional pair shares

## Features

### Trading Pairs
- **Permissionless Creation**: Anyone can create a new pair for any token combination
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Deposit to Pair**: Supply token pairs to earn PRISM tokens
- **Withdraw from Pair**: Burn PRISM tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade asset-alpha for asset-beta or vice versa
- **Preview System**: Preview swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `pair-counter`: Tracks total number of pairs created

### Data Maps
- `prism-pairs`: Stores pair metadata and pool balances
- `prism-balances`: Tracks PRISM token balances per owner
- `pair-lookup`: Maps token combinations to pair IDs

### Key Functions

#### Read-Only
- `get-pair`: Retrieve pair data by ID
- `get-prism-balance`: Check PRISM token balance for an owner
- `find-pair`: Look up pair ID by token combination
- `get-swap-output`: Calculate swap output with fees applied
- `preview-swap`: Preview swap result before execution

#### Public
- `create-pair`: Initialise a new trading pair with seed amounts
- `deposit-to-pair`: Deposit assets and mint PRISM tokens
- `withdraw-from-pair`: Burn PRISM tokens and withdraw assets
- `swap-alpha-for-beta`: Execute asset-alpha to asset-beta swap
- `swap-beta-for-alpha`: Execute asset-beta to asset-alpha swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Pair lacks sufficient pool depth |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-pair-exists | Pair already exists for token combination |
| u307 | err-pair-not-found | Pair does not exist |
| u308 | err-insufficient-balance | Insufficient PRISM token balance |

## Usage Examples

### Creating a Pair
```clarity
(contract-call? .prismdex create-pair
  'SP2..asset-alpha
  'SP2..asset-beta
  u1000000
  u1000000)
```

### Depositing Liquidity
```clarity
(contract-call? .prismdex deposit-to-pair
  u0        ;; pair-id
  u500000   ;; amount-alpha
  u500000   ;; amount-beta
  u1000)    ;; min-prism
```

### Swapping Tokens
```clarity
(contract-call? .prismdex swap-alpha-for-beta
  u0        ;; pair-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Withdrawing Liquidity
```clarity
(contract-call? .prismdex withdraw-from-pair
  u0       ;; pair-id
  u5000    ;; prism-burned
  u4900    ;; min-alpha
  u4900)   ;; min-beta
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify pair data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: PRISM

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```