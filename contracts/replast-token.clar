;; REPLAST Token - Fungible Token for Plastic Recycling Rewards
;; A comprehensive token system that rewards users for plastic waste recycling deposits
;; Features: minting, burning, transfers, allowances, and comprehensive balance management

;; Constants for error handling
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-insufficient-allowance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-token-exists (err u105))
(define-constant err-invalid-recipient (err u106))

;; Define the REPLAST fungible token with a maximum supply limit
(define-fungible-token replast-token u1000000000000) ;; 1 trillion tokens max supply

;; Contract owner (deployer)
(define-data-var contract-owner principal tx-sender)

;; Token metadata
(define-data-var token-name (string-ascii 64) "REPLAST")
(define-data-var token-symbol (string-ascii 10) "RPT")
(define-data-var token-decimals uint u6)
(define-data-var token-uri (optional (string-utf8 256)) (some u"https://replast.eco/token-metadata.json"))

;; Total supply tracking
(define-data-var total-supply uint u0)

;; Minting permissions - tracks authorized minters (e.g., plastic-rewards contract)
(define-map authorized-minters principal bool)

;; Token allowances for third-party spending (similar to ERC-20)
(define-map allowances {owner: principal, spender: principal} uint)

;; Burn tracking for environmental impact
(define-data-var total-burned uint u0)
(define-map user-burn-history principal uint)

;; Administrative functions

;; Transfer ownership of the contract
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Authorize a principal to mint tokens (e.g., plastic-rewards contract)
(define-public (set-minter-authorization (minter principal) (authorized bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (map-set authorized-minters minter authorized)
    (ok true)
  )
)

;; Token operations

;; Mint tokens - only authorized minters can mint
(define-public (mint (amount uint) (recipient principal))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (default-to false (map-get? authorized-minters tx-sender)) err-unauthorized)
    (asserts! (is-standard recipient) err-invalid-recipient)
    (try! (ft-mint? replast-token amount recipient))
    (var-set total-supply (+ (var-get total-supply) amount))
    (ok true)
  )
)

;; Burn tokens from sender's balance
(define-public (burn (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (ft-get-balance replast-token tx-sender) amount) err-insufficient-balance)
    (try! (ft-burn? replast-token amount tx-sender))
    (var-set total-supply (- (var-get total-supply) amount))
    (var-set total-burned (+ (var-get total-burned) amount))
    (map-set user-burn-history tx-sender 
      (+ (default-to u0 (map-get? user-burn-history tx-sender)) amount))
    (ok true)
  )
)

;; Standard transfer function
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-standard recipient) err-invalid-recipient)
    (try! (ft-transfer? replast-token amount sender recipient))
    (match memo to-print (print to-print) 0x)
    (ok true)
  )
)

;; Approve allowance for third-party spending
(define-public (approve (spender principal) (amount uint))
  (begin
    (asserts! (is-standard spender) err-invalid-recipient)
    (map-set allowances {owner: tx-sender, spender: spender} amount)
    (print {action: "approve", owner: tx-sender, spender: spender, amount: amount})
    (ok true)
  )
)

;; Transfer from allowance
(define-public (transfer-from (amount uint) (owner principal) (recipient principal) (memo (optional (buff 34))))
  (let (
    (current-allowance (default-to u0 (map-get? allowances {owner: owner, spender: tx-sender})))
  )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= current-allowance amount) err-insufficient-allowance)
    (asserts! (is-standard recipient) err-invalid-recipient)
    (try! (ft-transfer? replast-token amount owner recipient))
    (map-set allowances {owner: owner, spender: tx-sender} (- current-allowance amount))
    (match memo to-print (print to-print) 0x)
    (ok true)
  )
)

;; Read-only functions

;; Get token name
(define-read-only (get-name)
  (ok (var-get token-name))
)

;; Get token symbol
(define-read-only (get-symbol)
  (ok (var-get token-symbol))
)

;; Get token decimals
(define-read-only (get-decimals)
  (ok (var-get token-decimals))
)

;; Get token URI
(define-read-only (get-token-uri)
  (ok (var-get token-uri))
)

;; Get total supply
(define-read-only (get-total-supply)
  (ok (ft-get-supply replast-token))
)

;; Get balance of a principal
(define-read-only (get-balance (who principal))
  (ok (ft-get-balance replast-token who))
)

;; Get allowance amount
(define-read-only (get-allowance (owner principal) (spender principal))
  (ok (default-to u0 (map-get? allowances {owner: owner, spender: spender})))
)

;; Check if principal is authorized minter
(define-read-only (is-minter (who principal))
  (default-to false (map-get? authorized-minters who))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok (var-get contract-owner))
)

;; Get total burned tokens
(define-read-only (get-total-burned)
  (ok (var-get total-burned))
)

;; Get user burn history
(define-read-only (get-user-burn-history (who principal))
  (ok (default-to u0 (map-get? user-burn-history who)))
)

;; Environmental impact calculation (burned tokens represent carbon offset)
(define-read-only (get-carbon-offset-kg)
  (let (
    (burned-tokens (var-get total-burned))
    ;; Each burned token represents 0.1kg of CO2 offset
    (co2-offset (/ burned-tokens u10))
  )
    (ok co2-offset)
  )
)
