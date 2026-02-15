;; PrismDEX - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant dex-owner tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-pair-exists (err u306))
(define-constant err-pair-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant fee-precision u1000)
(define-constant swap-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var pair-counter uint u0)

;; Storage Maps
(define-map prism-pairs
  { pair-id: uint }
  {
    asset-alpha: principal,
    asset-beta: principal,
    pool-alpha: uint,
    pool-beta: uint,
    prism-supply: uint
  }
)

(define-map prism-balances
  { pair-id: uint, owner: principal }
  { prism-amount: uint }
)

(define-map pair-lookup
  { deployer: principal, asset-alpha: principal, asset-beta: principal }
  { pair-id: uint }
)

;; Read-only Functions

(define-read-only (get-pair (pair-id uint))
  (map-get? prism-pairs { pair-id: pair-id })
)

(define-read-only (get-prism-balance (pair-id uint) (owner principal))
  (default-to
    { prism-amount: u0 }
    (map-get? prism-balances { pair-id: pair-id, owner: owner })
  )
)

(define-read-only (find-pair (asset-alpha principal) (asset-beta principal))
  (map-get? pair-lookup { deployer: dex-owner, asset-alpha: asset-alpha, asset-beta: asset-beta })
)

(define-read-only (get-swap-output (amount-in uint) (pool-in uint) (pool-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- fee-precision swap-fee)) u0))
      (numerator (* amount-in-with-fee pool-out))
      (denominator (+ (* pool-in fee-precision) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (preview-swap (pair-id uint) (asset-in principal) (amount-in uint))
  (let
    (
      (pair (unwrap! (get-pair pair-id) err-pair-not-found))
      (asset-alpha (get asset-alpha pair))
      (asset-beta (get asset-beta pair))
      (pool-alpha (get pool-alpha pair))
      (pool-beta (get pool-beta pair))
    )
    (if (is-eq asset-in asset-alpha)
      (get-swap-output amount-in pool-alpha pool-beta)
      (if (is-eq asset-in asset-beta)
        (get-swap-output amount-in pool-beta pool-alpha)
        err-pair-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (create-pair (asset-alpha principal) (asset-beta principal) (seed-alpha uint) (seed-beta uint))
  (let
    (
      (pair-id (var-get pair-counter))
      (initial-prism (sqrti (* seed-alpha seed-beta)))
    )
    (asserts! (> seed-alpha u0) err-zero-amount)
    (asserts! (> seed-beta u0) err-zero-amount)
    (asserts! (is-none (find-pair asset-alpha asset-beta)) err-pair-exists)

    ;; Store pair state
    (map-set prism-pairs
      { pair-id: pair-id }
      {
        asset-alpha: asset-alpha,
        asset-beta: asset-beta,
        pool-alpha: seed-alpha,
        pool-beta: seed-beta,
        prism-supply: initial-prism
      }
    )

    ;; Register pair
    (map-set pair-lookup
      { deployer: dex-owner, asset-alpha: asset-alpha, asset-beta: asset-beta }
      { pair-id: pair-id }
    )

    ;; Credit initial prism tokens
    (map-set prism-balances
      { pair-id: pair-id, owner: tx-sender }
      { prism-amount: initial-prism }
    )

    ;; Advance counter
    (var-set pair-counter (+ pair-id u1))

    (ok pair-id)
  )
)

(define-public (deposit-to-pair (pair-id uint) (amount-alpha uint) (amount-beta uint) (min-prism uint))
  (let
    (
      (pair (unwrap! (get-pair pair-id) err-pair-not-found))
      (pool-alpha (get pool-alpha pair))
      (pool-beta (get pool-beta pair))
      (prism-supply (get prism-supply pair))
      (prism-minted (min-of
        (/ (* amount-alpha prism-supply) pool-alpha)
        (/ (* amount-beta prism-supply) pool-beta)
      ))
      (current-prism (get prism-amount (get-prism-balance pair-id tx-sender)))
    )
    (asserts! (> amount-alpha u0) err-zero-amount)
    (asserts! (> amount-beta u0) err-zero-amount)
    (asserts! (>= prism-minted min-prism) err-slippage-exceeded)

    ;; Update pools
    (map-set prism-pairs
      { pair-id: pair-id }
      (merge pair {
        pool-alpha: (+ pool-alpha amount-alpha),
        pool-beta: (+ pool-beta amount-beta),
        prism-supply: (+ prism-supply prism-minted)
      })
    )

    ;; Update prism balance
    (map-set prism-balances
      { pair-id: pair-id, owner: tx-sender }
      { prism-amount: (+ current-prism prism-minted) }
    )

    (ok prism-minted)
  )
)

(define-public (withdraw-from-pair (pair-id uint) (prism-burned uint) (min-alpha uint) (min-beta uint))
  (let
    (
      (pair (unwrap! (get-pair pair-id) err-pair-not-found))
      (pool-alpha (get pool-alpha pair))
      (pool-beta (get pool-beta pair))
      (prism-supply (get prism-supply pair))
      (current-prism (get prism-amount (get-prism-balance pair-id tx-sender)))
      (out-alpha (/ (* prism-burned pool-alpha) prism-supply))
      (out-beta (/ (* prism-burned pool-beta) prism-supply))
    )
    (asserts! (> prism-burned u0) err-zero-amount)
    (asserts! (>= current-prism prism-burned) err-insufficient-balance)
    (asserts! (>= out-alpha min-alpha) err-slippage-exceeded)
    (asserts! (>= out-beta min-beta) err-slippage-exceeded)

    ;; Update pools
    (map-set prism-pairs
      { pair-id: pair-id }
      (merge pair {
        pool-alpha: (- pool-alpha out-alpha),
        pool-beta: (- pool-beta out-beta),
        prism-supply: (- prism-supply prism-burned)
      })
    )

    ;; Update prism balance
    (map-set prism-balances
      { pair-id: pair-id, owner: tx-sender }
      { prism-amount: (- current-prism prism-burned) }
    )

    (ok { out-alpha: out-alpha, out-beta: out-beta })
  )
)

(define-public (swap-alpha-for-beta (pair-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pair (unwrap! (get-pair pair-id) err-pair-not-found))
      (pool-alpha (get pool-alpha pair))
      (pool-beta (get pool-beta pair))
      (amount-out (unwrap! (get-swap-output amount-in pool-alpha pool-beta) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update pools
    (map-set prism-pairs
      { pair-id: pair-id }
      (merge pair {
        pool-alpha: (+ pool-alpha amount-in),
        pool-beta: (- pool-beta amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (swap-beta-for-alpha (pair-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pair (unwrap! (get-pair pair-id) err-pair-not-found))
      (pool-alpha (get pool-alpha pair))
      (pool-beta (get pool-beta pair))
      (amount-out (unwrap! (get-swap-output amount-in pool-beta pool-alpha) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update pools
    (map-set prism-pairs
      { pair-id: pair-id }
      (merge pair {
        pool-alpha: (- pool-alpha amount-out),
        pool-beta: (+ pool-beta amount-in)
      })
    )

    (ok amount-out)
  )
)