# Matrix Assets

Matrix Assets is a revolutionary DeFi protocol that enables the creation of synthetic assets through an innovative multi-collateral matrix system. The protocol allows users to mint synthetic representations of real-world assets, cryptocurrencies, and novel financial instruments with unprecedented capital efficiency through interconnected collateral pools that cross-collateralize each other.

The protocol features a modular smart contract architecture with upgradeable synthetic asset factories, automated liquidation engines using Dutch auction mechanisms, and cross-chain bridge compatibility for multi-blockchain collateral deposits. At its core, the Matrix Collateral Engine utilizes machine learning-driven optimization algorithms through Adaptive Yield Vaults that automatically rebalance collateral across DeFi protocols while maintaining required collateralization ratios. The system is governed by the MTRX token, which captures protocol fees and provides staking rewards that scale with portfolio diversity.

# Matrix Assets Protocol

A revolutionary DeFi protocol on the Stacks blockchain that enables the creation of synthetic assets through an innovative multi-collateral matrix system.

## Overview

Matrix Assets allows users to mint synthetic representations of real-world assets, cryptocurrencies, and novel financial instruments with capital efficiency through interconnected collateral pools. The protocol features automated liquidation mechanisms, cross-collateralization support, and governance token integration.

## Key Features

- **Multi-Collateral Synthetic Assets**: Create and mint synthetic assets backed by STX collateral
- **Overcollateralization**: Minimum 150% collateralization ratio ensures system stability
- **Automated Liquidations**: Undercollateralized positions can be liquidated by any user
- **Protocol Governance**: MTRX token staking for protocol participation
- **Fee Collection**: 0.3% minting fee captured by the protocol
- **Upgradeable Architecture**: Asset creation and management by protocol owner

## Smart Contract Functions

### Asset Management

#### `create-synthetic-asset`
```clarity
(create-synthetic-asset (name (string-ascii 32)) (symbol (string-ascii 10)) (collateral-ratio uint))
```
Creates a new synthetic asset type. Only callable by contract owner.

**Parameters:**
- `name`: Full name of the synthetic asset (e.g., "Synthetic Gold")
- `symbol`: Ticker symbol (e.g., "sGOLD")
- `collateral-ratio`: Minimum collateralization ratio (must be ≥150)

**Returns:** Asset ID (uint)

### Collateral Operations

#### `deposit-collateral`
```clarity
(deposit-collateral (asset-id uint) (amount uint))
```
Deposits STX as collateral for a specific synthetic asset.

**Parameters:**
- `asset-id`: ID of the synthetic asset
- `amount`: Amount of STX to deposit (in microSTX)

#### `withdraw-collateral`
```clarity
(withdraw-collateral (asset-id uint) (amount uint))
```
Withdraws collateral while maintaining minimum collateralization ratio.

**Parameters:**
- `asset-id`: ID of the synthetic asset
- `amount`: Amount of STX to withdraw (in microSTX)

**Note:** Transaction fails if withdrawal would under-collateralize the position.

### Synthetic Asset Operations

#### `mint-synthetic`
```clarity
(mint-synthetic (asset-id uint) (amount uint))
```
Mints synthetic assets against deposited collateral.

**Parameters:**
- `asset-id`: ID of the synthetic asset to mint
- `amount`: Amount of synthetic tokens to mint

**Fee:** 0.3% of minted amount is collected as protocol fee.

#### `burn-synthetic`
```clarity
(burn-synthetic (asset-id uint) (amount uint))
```
Burns synthetic assets to reduce debt and unlock collateral.

**Parameters:**
- `asset-id`: ID of the synthetic asset
- `amount`: Amount of synthetic tokens to burn

### Liquidation

#### `liquidate-position`
```clarity
(liquidate-position (user principal) (asset-id uint))
```
Liquidates an undercollateralized position (ratio < 150%).

**Parameters:**
- `user`: Address of the position holder to liquidate
- `asset-id`: ID of the synthetic asset

**Requirements:**
- Position must be undercollateralized
- Liquidator must hold enough synthetic tokens to cover the debt

**Incentive:** Liquidator receives all collateral in exchange for burning synthetic tokens.

### Governance

#### `stake-mtrx`
```clarity
(stake-mtrx (amount uint))
```
Stakes MTRX governance tokens in the protocol.

#### `unstake-mtrx`
```clarity
(unstake-mtrx (amount uint))
```
Unstakes MTRX governance tokens from the protocol.

### Read-Only Functions

#### `get-synthetic-asset`
Returns details about a synthetic asset.

#### `get-user-collateral`
Returns a user's collateral position for a specific asset.

#### `get-synthetic-balance`
Returns a user's synthetic token balance.

#### `get-collateralization-ratio`
Calculates the current collateralization ratio for a user's position.

#### `is-liquidatable`
Checks if a position is eligible for liquidation.

#### `get-protocol-stats`
Returns overall protocol statistics:
- Total collateral locked
- Total synthetic assets minted
- Protocol fees collected
- Protocol active status

#### `get-mtrx-stake`
Returns the MTRX staking balance for a user.

## Usage Examples

### Creating a Synthetic Asset (Owner Only)

```clarity
;; Create a synthetic gold asset
(contract-call? .matrix-assets create-synthetic-asset "Synthetic Gold" "sGOLD" u150)
```

### Minting Synthetic Assets

```clarity
;; 1. Deposit collateral (1000 STX)
(contract-call? .matrix-assets deposit-collateral u1 u1000000000)

;; 2. Mint synthetic assets (600 synthetic tokens with 150% collateralization)
(contract-call? .matrix-assets mint-synthetic u1 u600000000)
```

### Liquidating a Position

```clarity
;; Liquidate user's undercollateralized position
(contract-call? .matrix-assets liquidate-position 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1)
```

### Checking Position Health

```clarity
;; Check collateralization ratio
(contract-call? .matrix-assets get-collateralization-ratio 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1)

;; Check if liquidatable
(contract-call? .matrix-assets is-liquidatable 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1)
```

## Protocol Economics

### Collateralization

- **Minimum Ratio**: 150% (configurable per asset)
- **Liquidation Threshold**: Below 150%
- **Collateral Type**: STX (Stacks native token)

### Fees

- **Minting Fee**: 0.3% (30 basis points)
- **Fee Distribution**: Accumulated in protocol treasury
- **Withdrawal**: Owner can withdraw collected fees

### MTRX Token

- **Purpose**: Governance and protocol participation
- **Staking**: Users can stake MTRX to participate in governance
- **Rewards**: Scaling rewards based on portfolio diversity (implementation depends on external reward mechanism)

## Security Features

1. **Overcollateralization**: All positions must maintain minimum 150% collateral
2. **Liquidation Mechanism**: Market-driven liquidations incentivize position health
3. **Protocol Pause**: Owner can pause protocol in emergency situations
4. **Asset Toggle**: Individual synthetic assets can be activated/deactivated
5. **Position Tracking**: Real-time monitoring of collateralization ratios

## Technical Architecture

### Data Structures

- **synthetic-assets**: Registry of all synthetic asset types
- **user-collateral**: User collateral positions per asset
- **synthetic-balances**: User synthetic token balances
- **mtrx-staked**: Governance token staking records

### Constants

- `min-collateral-ratio`: 150 (150%)
- `protocol-fee-bps`: 30 (0.3%)

## Admin Functions

### `toggle-protocol-status`
Pauses or resumes the protocol (owner only).

### `toggle-asset-status`
Activates or deactivates a specific synthetic asset (owner only).

### `withdraw-protocol-fees`
Withdraws accumulated protocol fees to a specified recipient (owner only).

## Integration Guide

### For dApp Developers

1. **Connect Wallet**: Use Stacks wallet providers (Hiro, Xverse, Leather)
2. **Check Asset Info**: Query available synthetic assets
3. **Monitor Positions**: Track user collateralization ratios
4. **Execute Transactions**: Call contract functions through web3 libraries

### For Liquidation Bots

1. Monitor positions using `get-collateralization-ratio`
2. Identify liquidatable positions with `is-liquidatable`
3. Execute liquidations when profitable
4. Calculate liquidation incentives based on collateral value

## Deployment

### Prerequisites

- Clarinet CLI installed
- Stacks wallet with STX for deployment
- Testnet/Mainnet access

### Deployment Steps

```bash
# 1. Initialize Clarinet project
clarinet new matrix-assets-project
cd matrix-assets-project

# 2. Add contract
cp matrix-assets.clar contracts/

# 3. Deploy to testnet
clarinet deploy --testnet

# 4. Deploy to mainnet (after testing)
clarinet deploy --mainnet
```

## Risk Considerations

1. **Smart Contract Risk**: Audit recommended before mainnet deployment
2. **Oracle Risk**: Price feeds for synthetic assets require external oracles
3. **Liquidation Risk**: Rapid price movements may cause cascading liquidations
4. **Collateral Risk**: STX price volatility affects system stability
5. **Governance Risk**: Centralized owner controls require trust or migration to DAO

## Future Enhancements

- Multi-collateral support (BTC, other SIP-010 tokens)
- On-chain oracle integration for price feeds
- Dutch auction liquidation mechanism
- Cross-chain bridge integration
- Automated market maker (AMM) for synthetic assets
- Full DAO governance implementation
- Yield optimization strategies
- Insurance fund for protocol stability

## Disclaimer

This protocol involves significant financial risk. Users should:
- Understand overcollateralization requirements
- Monitor position health regularly
- Be prepared for liquidation if collateral value drops
- Only use funds they can afford to lose

Matrix Assets is experimental DeFi technology. Use at your own risk.
