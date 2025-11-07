;; Matrix Assets - DeFi Synthetic Asset Protocol
;; A multi-collateral protocol for minting synthetic assets with cross-collateralization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-collateral (err u102))
(define-constant err-asset-not-found (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-undercollateralized (err u105))
(define-constant err-liquidation-not-allowed (err u106))
(define-constant err-already-exists (err u107))
(define-constant err-transfer-failed (err u108))

;; Minimum collateralization ratio (150%)
(define-constant min-collateral-ratio u150)

;; Protocol fee (0.3% = 30 basis points)
(define-constant protocol-fee-bps u30)

;; Data Variables
(define-data-var protocol-active bool true)
(define-data-var total-collateral-locked uint u0)
(define-data-var total-synthetic-minted uint u0)
(define-data-var protocol-fee-collected uint u0)

;; Data Maps

;; Synthetic asset registry
(define-map synthetic-assets
  { asset-id: uint }
  {
    name: (string-ascii 32),
    symbol: (string-ascii 10),
    total-supply: uint,
    active: bool,
    min-collateral-ratio: uint
  }
)

;; User collateral positions
(define-map user-collateral
  { user: principal, asset-id: uint }
  {
    collateral-amount: uint,
    synthetic-minted: uint,
    last-interaction: uint
  }
)

;; User synthetic balances
(define-map synthetic-balances
  { user: principal, asset-id: uint }
  uint
)

;; Asset ID counter
(define-data-var next-asset-id uint u1)

;; Governance token staking
(define-map mtrx-staked
  principal
  uint
)

(define-data-var total-mtrx-staked uint u0)

;; Read-only functions

(define-read-only (get-synthetic-asset (asset-id uint))
  (map-get? synthetic-assets { asset-id: asset-id })
)

(define-read-only (get-user-collateral (user principal) (asset-id uint))
  (map-get? user-collateral { user: user, asset-id: asset-id })
)

(define-read-only (get-synthetic-balance (user principal) (asset-id uint))
  (default-to u0 (map-get? synthetic-balances { user: user, asset-id: asset-id }))
)

(define-read-only (get-collateralization-ratio (user principal) (asset-id uint))
  (let
    (
      (position (unwrap! (get-user-collateral user asset-id) (ok u0)))
      (collateral (get collateral-amount position))
      (minted (get synthetic-minted position))
    )
    (if (is-eq minted u0)
      (ok u0)
      (ok (/ (* collateral u100) minted))
    )
  )
)

(define-read-only (is-liquidatable (user principal) (asset-id uint))
  (let
    (
      (ratio (unwrap! (get-collateralization-ratio user asset-id) (ok false)))
    )
    (ok (< ratio min-collateral-ratio))
  )
)

(define-read-only (get-protocol-stats)
  (ok {
    total-collateral: (var-get total-collateral-locked),
    total-synthetic: (var-get total-synthetic-minted),
    fees-collected: (var-get protocol-fee-collected),
    active: (var-get protocol-active)
  })
)

(define-read-only (get-mtrx-stake (user principal))
  (default-to u0 (map-get? mtrx-staked user))
)

;; Private functions

(define-private (calculate-fee (amount uint))
  (/ (* amount protocol-fee-bps) u10000)
)

;; Public functions

;; Create a new synthetic asset (owner only)
(define-public (create-synthetic-asset (name (string-ascii 32)) (symbol (string-ascii 10)) (collateral-ratio uint))
  (let
    (
      (asset-id (var-get next-asset-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= collateral-ratio min-collateral-ratio) err-invalid-amount)
    
    (map-set synthetic-assets
      { asset-id: asset-id }
      {
        name: name,
        symbol: symbol,
        total-supply: u0,
        active: true,
        min-collateral-ratio: collateral-ratio
      }
    )
    
    (var-set next-asset-id (+ asset-id u1))
    (ok asset-id)
  )
)

;; Deposit collateral
(define-public (deposit-collateral (asset-id uint) (amount uint))
  (let
    (
      (asset (unwrap! (get-synthetic-asset asset-id) err-asset-not-found))
      (current-position (default-to 
        { collateral-amount: u0, synthetic-minted: u0, last-interaction: block-height }
        (get-user-collateral tx-sender asset-id)
      ))
    )
    (asserts! (var-get protocol-active) err-not-authorized)
    (asserts! (get active asset) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX collateral to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update user position
    (map-set user-collateral
      { user: tx-sender, asset-id: asset-id }
      {
        collateral-amount: (+ (get collateral-amount current-position) amount),
        synthetic-minted: (get synthetic-minted current-position),
        last-interaction: block-height
      }
    )
    
    ;; Update total collateral
    (var-set total-collateral-locked (+ (var-get total-collateral-locked) amount))
    
    (ok true)
  )
)

;; Mint synthetic assets
(define-public (mint-synthetic (asset-id uint) (amount uint))
  (let
    (
      (asset (unwrap! (get-synthetic-asset asset-id) err-asset-not-found))
      (position (unwrap! (get-user-collateral tx-sender asset-id) err-insufficient-collateral))
      (collateral (get collateral-amount position))
      (current-minted (get synthetic-minted position))
      (new-minted (+ current-minted amount))
      (required-collateral (/ (* new-minted (get min-collateral-ratio asset)) u100))
      (fee (calculate-fee amount))
      (net-amount (- amount fee))
    )
    (asserts! (var-get protocol-active) err-not-authorized)
    (asserts! (get active asset) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= collateral required-collateral) err-insufficient-collateral)
    
    ;; Update user position
    (map-set user-collateral
      { user: tx-sender, asset-id: asset-id }
      {
        collateral-amount: collateral,
        synthetic-minted: new-minted,
        last-interaction: block-height
      }
    )
    
    ;; Update synthetic balance
    (map-set synthetic-balances
      { user: tx-sender, asset-id: asset-id }
      (+ (get-synthetic-balance tx-sender asset-id) net-amount)
    )
    
    ;; Update asset total supply
    (map-set synthetic-assets
      { asset-id: asset-id }
      (merge asset { total-supply: (+ (get total-supply asset) amount) })
    )
    
    ;; Update protocol stats
    (var-set total-synthetic-minted (+ (var-get total-synthetic-minted) amount))
    (var-set protocol-fee-collected (+ (var-get protocol-fee-collected) fee))
    
    (ok net-amount)
  )
)

;; Burn synthetic assets to reclaim collateral
(define-public (burn-synthetic (asset-id uint) (amount uint))
  (let
    (
      (asset (unwrap! (get-synthetic-asset asset-id) err-asset-not-found))
      (position (unwrap! (get-user-collateral tx-sender asset-id) err-insufficient-collateral))
      (balance (get-synthetic-balance tx-sender asset-id))
      (current-minted (get synthetic-minted position))
    )
    (asserts! (>= balance amount) err-invalid-amount)
    (asserts! (>= current-minted amount) err-invalid-amount)
    
    ;; Update synthetic balance
    (map-set synthetic-balances
      { user: tx-sender, asset-id: asset-id }
      (- balance amount)
    )
    
    ;; Update user position
    (map-set user-collateral
      { user: tx-sender, asset-id: asset-id }
      {
        collateral-amount: (get collateral-amount position),
        synthetic-minted: (- current-minted amount),
        last-interaction: block-height
      }
    )
    
    ;; Update asset total supply
    (map-set synthetic-assets
      { asset-id: asset-id }
      (merge asset { total-supply: (- (get total-supply asset) amount) })
    )
    
    ;; Update protocol stats
    (var-set total-synthetic-minted (- (var-get total-synthetic-minted) amount))
    
    (ok true)
  )
)

;; Withdraw collateral
(define-public (withdraw-collateral (asset-id uint) (amount uint))
  (let
    (
      (position (unwrap! (get-user-collateral tx-sender asset-id) err-insufficient-collateral))
      (collateral (get collateral-amount position))
      (minted (get synthetic-minted position))
      (new-collateral (- collateral amount))
      (asset (unwrap! (get-synthetic-asset asset-id) err-asset-not-found))
      (required-collateral (/ (* minted (get min-collateral-ratio asset)) u100))
    )
    (asserts! (>= collateral amount) err-invalid-amount)
    (asserts! (or (is-eq minted u0) (>= new-collateral required-collateral)) err-undercollateralized)
    
    ;; Transfer collateral back to user
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    ;; Update user position
    (map-set user-collateral
      { user: tx-sender, asset-id: asset-id }
      {
        collateral-amount: new-collateral,
        synthetic-minted: minted,
        last-interaction: block-height
      }
    )
    
    ;; Update total collateral
    (var-set total-collateral-locked (- (var-get total-collateral-locked) amount))
    
    (ok true)
  )
)

;; Liquidate undercollateralized position
(define-public (liquidate-position (user principal) (asset-id uint))
  (let
    (
      (liquidatable (unwrap! (is-liquidatable user asset-id) err-not-authorized))
      (position (unwrap! (get-user-collateral user asset-id) err-asset-not-found))
      (collateral (get collateral-amount position))
      (minted (get synthetic-minted position))
      (liquidator-balance (get-synthetic-balance tx-sender asset-id))
    )
    (asserts! liquidatable err-liquidation-not-allowed)
    (asserts! (>= liquidator-balance minted) err-insufficient-collateral)
    
    ;; Burn liquidator's synthetic tokens
    (map-set synthetic-balances
      { user: tx-sender, asset-id: asset-id }
      (- liquidator-balance minted)
    )
    
    ;; Transfer collateral to liquidator
    (try! (as-contract (stx-transfer? collateral tx-sender tx-sender)))
    
    ;; Clear user position
    (map-delete user-collateral { user: user, asset-id: asset-id })
    
    ;; Update totals
    (var-set total-collateral-locked (- (var-get total-collateral-locked) collateral))
    
    (ok true)
  )
)

;; Stake MTRX governance tokens
(define-public (stake-mtrx (amount uint))
  (let
    (
      (current-stake (get-mtrx-stake tx-sender))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set mtrx-staked tx-sender (+ current-stake amount))
    (var-set total-mtrx-staked (+ (var-get total-mtrx-staked) amount))
    
    (ok true)
  )
)

;; Unstake MTRX governance tokens
(define-public (unstake-mtrx (amount uint))
  (let
    (
      (current-stake (get-mtrx-stake tx-sender))
    )
    (asserts! (>= current-stake amount) err-invalid-amount)
    
    (map-set mtrx-staked tx-sender (- current-stake amount))
    (var-set total-mtrx-staked (- (var-get total-mtrx-staked) amount))
    
    (ok true)
  )
)

;; Admin functions

(define-public (toggle-protocol-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set protocol-active (not (var-get protocol-active)))
    (ok (var-get protocol-active))
  )
)

(define-public (toggle-asset-status (asset-id uint))
  (let
    (
      (asset (unwrap! (get-synthetic-asset asset-id) err-asset-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set synthetic-assets
      { asset-id: asset-id }
      (merge asset { active: (not (get active asset)) })
    )
    
    (ok true)
  )
)

(define-public (withdraw-protocol-fees (recipient principal))
  (let
    (
      (fees (var-get protocol-fee-collected))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fees u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? fees tx-sender recipient)))
    (var-set protocol-fee-collected u0)
    
    (ok fees)
  )
)
