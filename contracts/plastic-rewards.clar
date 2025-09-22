;; Plastic Rewards Contract - Core logic for REPLAST plastic recycling incentive system
;; Handles user registration, plastic deposits, reward calculation, and environmental impact tracking
;; Integrates with replast-token contract for reward distribution

;; Constants for error handling
(define-constant err-owner-only (err u200))
(define-constant err-user-not-found (err u201))
(define-constant err-user-already-exists (err u202))
(define-constant err-invalid-plastic-type (err u203))
(define-constant err-invalid-weight (err u204))
(define-constant err-deposit-not-found (err u205))
(define-constant err-already-processed (err u206))
(define-constant err-invalid-collector (err u207))
(define-constant err-insufficient-rewards-pool (err u208))
(define-constant err-campaign-not-found (err u209))
(define-constant err-campaign-expired (err u210))

;; Plastic type constants with reward rates (tokens per kg)
(define-constant plastic-type-pet u1) ;; PET bottles: 10 tokens/kg
(define-constant plastic-type-hdpe u2) ;; HDPE containers: 8 tokens/kg
(define-constant plastic-type-mixed u3) ;; Mixed plastics: 5 tokens/kg
(define-constant plastic-type-film u4) ;; Film plastics: 3 tokens/kg

;; Reward rates per kilogram (in micro-tokens, 6 decimals)
(define-constant reward-rate-pet u10000000) ;; 10 tokens per kg
(define-constant reward-rate-hdpe u8000000) ;; 8 tokens per kg
(define-constant reward-rate-mixed u5000000) ;; 5 tokens per kg
(define-constant reward-rate-film u3000000) ;; 3 tokens per kg

;; Minimum weight threshold (100g = 100000 micro-kg)
(define-constant min-deposit-weight u100000)

;; Contract deployer/owner
(define-data-var contract-owner principal tx-sender)

;; Total system statistics
(define-data-var total-deposits uint u0)
(define-data-var total-plastic-weight uint u0) ;; in grams
(define-data-var total-rewards-distributed uint u0)
(define-data-var total-users uint u0)

;; Token contract reference (will be set by owner)
(define-data-var token-contract (optional principal) none)

;; User profile structure
(define-map users principal {
  registered-at: uint,
  total-deposits: uint,
  total-weight: uint, ;; in grams
  total-rewards: uint,
  bonus-multiplier: uint, ;; base 100 = 1x, 150 = 1.5x
  last-deposit: uint
})

;; Deposit records
(define-map deposits uint {
  user: principal,
  plastic-type: uint,
  weight: uint, ;; in grams
  collector: principal,
  timestamp: uint,
  reward-amount: uint,
  processed: bool,
  location: (string-ascii 64),
  batch-id: (string-ascii 32)
})

;; Deposit counter for unique IDs
(define-data-var next-deposit-id uint u1)

;; Authorized collectors (recycling centers, collection points)
(define-map authorized-collectors principal {
  name: (string-ascii 64),
  location: (string-ascii 128),
  active: bool,
  total-collected: uint
})

;; Reward campaigns for bonus incentives
(define-map campaigns uint {
  name: (string-ascii 64),
  description: (string-ascii 256),
  start-block: uint,
  end-block: uint,
  bonus-multiplier: uint, ;; base 100
  target-plastic-type: (optional uint),
  active: bool
})

(define-data-var next-campaign-id uint u1)

;; Environmental impact tracking
(define-data-var co2-saved uint u0) ;; in grams of CO2

;; Administrative functions

;; Set token contract reference
(define-public (set-token-contract (contract principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (var-set token-contract (some contract))
    (ok true)
  )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Authorize a collector
(define-public (add-collector (collector principal) (name (string-ascii 64)) (location (string-ascii 128)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (map-set authorized-collectors collector {
      name: name,
      location: location,
      active: true,
      total-collected: u0
    })
    (ok true)
  )
)

;; Deactivate a collector
(define-public (deactivate-collector (collector principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (match (map-get? authorized-collectors collector)
      collector-info (begin
        (map-set authorized-collectors collector 
          (merge collector-info {active: false}))
        (ok true)
      )
      err-invalid-collector
    )
  )
)

;; User functions

;; Register a new user
(define-public (register-user)
  (let (
    (user tx-sender)
    (current-block stacks-block-height)
  )
    (asserts! (is-none (map-get? users user)) err-user-already-exists)
    (map-set users user {
      registered-at: current-block,
      total-deposits: u0,
      total-weight: u0,
      total-rewards: u0,
      bonus-multiplier: u100, ;; 1x multiplier initially
      last-deposit: u0
    })
    (var-set total-users (+ (var-get total-users) u1))
    (print {action: "user-registered", user: user, block: current-block})
    (ok true)
  )
)

;; Record a plastic deposit and calculate rewards
(define-public (record-deposit (user principal) (plastic-type uint) (weight uint) (location (string-ascii 64)) (batch-id (string-ascii 32)))
  (let (
    (deposit-id (var-get next-deposit-id))
    (collector tx-sender)
    (current-block stacks-block-height)
    (reward-amount (calculate-reward plastic-type weight user))
  )
    ;; Validate inputs
    (asserts! (is-some (map-get? users user)) err-user-not-found)
    (asserts! (> weight min-deposit-weight) err-invalid-weight)
    (asserts! (is-valid-plastic-type plastic-type) err-invalid-plastic-type)
    (asserts! (is-authorized-collector collector) err-invalid-collector)
    
    ;; Record the deposit
    (map-set deposits deposit-id {
      user: user,
      plastic-type: plastic-type,
      weight: weight,
      collector: collector,
      timestamp: current-block,
      reward-amount: reward-amount,
      processed: false,
      location: location,
      batch-id: batch-id
    })
    
    ;; Update deposit counter
    (var-set next-deposit-id (+ deposit-id u1))
    
    ;; Update user stats
    (update-user-stats user weight reward-amount)
    
    ;; Update system stats
    (var-set total-deposits (+ (var-get total-deposits) u1))
    (var-set total-plastic-weight (+ (var-get total-plastic-weight) weight))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    
    ;; Update collector stats
    (update-collector-stats collector weight)
    
    ;; Calculate environmental impact
    (update-environmental-impact plastic-type weight)
    
    (print {
      action: "deposit-recorded",
      deposit-id: deposit-id,
      user: user,
      plastic-type: plastic-type,
      weight: weight,
      reward-amount: reward-amount
    })
    
    (ok deposit-id)
  )
)

;; Process deposit and mint rewards
(define-public (process-deposit (deposit-id uint))
  (let (
    (deposit-info (unwrap! (map-get? deposits deposit-id) err-deposit-not-found))
    (token-contract-addr (unwrap! (var-get token-contract) err-insufficient-rewards-pool))
  )
    (asserts! (is-eq tx-sender (get collector deposit-info)) err-invalid-collector)
    (asserts! (not (get processed deposit-info)) err-already-processed)
    
    ;; Mark deposit as processed
    (map-set deposits deposit-id (merge deposit-info {processed: true}))
    
    ;; Mint rewards to user - this would need to call the token contract
    ;; For now, we'll just mark it as processed
    (print {
      action: "deposit-processed",
      deposit-id: deposit-id,
      user: (get user deposit-info),
      reward-amount: (get reward-amount deposit-info)
    })
    
    (ok true)
  )
)

;; Campaign management

;; Create a reward campaign
(define-public (create-campaign 
  (name (string-ascii 64)) 
  (description (string-ascii 256)) 
  (duration-blocks uint) 
  (bonus-multiplier uint) 
  (target-plastic-type (optional uint))
)
  (let (
    (campaign-id (var-get next-campaign-id))
    (current-block stacks-block-height)
    (end-block (+ current-block duration-blocks))
  )
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (map-set campaigns campaign-id {
      name: name,
      description: description,
      start-block: current-block,
      end-block: end-block,
      bonus-multiplier: bonus-multiplier,
      target-plastic-type: target-plastic-type,
      active: true
    })
    (var-set next-campaign-id (+ campaign-id u1))
    (print {action: "campaign-created", campaign-id: campaign-id, name: name})
    (ok campaign-id)
  )
)

;; Private helper functions

;; Calculate reward amount for a deposit
(define-private (calculate-reward (plastic-type uint) (weight uint) (user principal))
  (let (
    (base-rate (get-plastic-reward-rate plastic-type))
    (user-info (default-to {registered-at: u0, total-deposits: u0, total-weight: u0, total-rewards: u0, bonus-multiplier: u100, last-deposit: u0} 
                          (map-get? users user)))
    (user-multiplier (get bonus-multiplier user-info))
    (base-reward (/ (* weight base-rate) u1000000)) ;; Convert from grams to kg
    (final-reward (/ (* base-reward user-multiplier) u100))
  )
    final-reward
  )
)

;; Get reward rate for plastic type
(define-private (get-plastic-reward-rate (plastic-type uint))
  (if (is-eq plastic-type plastic-type-pet)
    reward-rate-pet
    (if (is-eq plastic-type plastic-type-hdpe)
      reward-rate-hdpe
      (if (is-eq plastic-type plastic-type-mixed)
        reward-rate-mixed
        reward-rate-film
      )
    )
  )
)

;; Validate plastic type
(define-private (is-valid-plastic-type (plastic-type uint))
  (or (is-eq plastic-type plastic-type-pet)
      (is-eq plastic-type plastic-type-hdpe)
      (is-eq plastic-type plastic-type-mixed)
      (is-eq plastic-type plastic-type-film))
)

;; Check if collector is authorized
(define-private (is-authorized-collector (collector principal))
  (match (map-get? authorized-collectors collector)
    collector-info (get active collector-info)
    false
  )
)

;; Update user statistics
(define-private (update-user-stats (user principal) (weight uint) (reward-amount uint))
  (match (map-get? users user)
    user-info (map-set users user {
      registered-at: (get registered-at user-info),
      total-deposits: (+ (get total-deposits user-info) u1),
      total-weight: (+ (get total-weight user-info) weight),
      total-rewards: (+ (get total-rewards user-info) reward-amount),
      bonus-multiplier: (calculate-user-bonus-multiplier user-info),
      last-deposit: stacks-block-height
    })
    false ;; Should not happen as we check user exists
  )
)

;; Calculate user bonus multiplier based on activity
(define-private (calculate-user-bonus-multiplier (user-info {registered-at: uint, total-deposits: uint, total-weight: uint, total-rewards: uint, bonus-multiplier: uint, last-deposit: uint}))
  (let (
    (deposit-count (get total-deposits user-info))
    (weight (get total-weight user-info))
  )
    (if (>= deposit-count u50) ;; 50+ deposits = 1.5x multiplier
      u150
      (if (>= deposit-count u20) ;; 20+ deposits = 1.25x multiplier
        u125
        (if (>= deposit-count u10) ;; 10+ deposits = 1.1x multiplier
          u110
          u100 ;; base multiplier
        )
      )
    )
  )
)

;; Update collector statistics
(define-private (update-collector-stats (collector principal) (weight uint))
  (match (map-get? authorized-collectors collector)
    collector-info (map-set authorized-collectors collector 
      (merge collector-info {total-collected: (+ (get total-collected collector-info) weight)}))
    false
  )
)

;; Update environmental impact calculations
(define-private (update-environmental-impact (plastic-type uint) (weight uint))
  (let (
    ;; Different plastic types save different amounts of CO2
    ;; PET: 1.8kg CO2 per kg plastic, others: 1.5kg CO2 per kg
    (co2-factor (if (is-eq plastic-type plastic-type-pet) u1800 u1500))
    (co2-saved-grams (/ (* weight co2-factor) u1000)) ;; weight in grams
  )
    (var-set co2-saved (+ (var-get co2-saved) co2-saved-grams))
  )
)

;; Read-only functions

;; Get user profile
(define-read-only (get-user-profile (user principal))
  (map-get? users user)
)

;; Get deposit information
(define-read-only (get-deposit (deposit-id uint))
  (map-get? deposits deposit-id)
)

;; Get collector information
(define-read-only (get-collector-info (collector principal))
  (map-get? authorized-collectors collector)
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-deposits: (var-get total-deposits),
    total-plastic-weight: (var-get total-plastic-weight),
    total-rewards-distributed: (var-get total-rewards-distributed),
    total-users: (var-get total-users),
    co2-saved: (var-get co2-saved)
  }
)

;; Get reward rate for plastic type
(define-read-only (get-reward-rate (plastic-type uint))
  (ok (get-plastic-reward-rate plastic-type))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; Get next deposit ID
(define-read-only (get-next-deposit-id)
  (var-get next-deposit-id)
)

;; Calculate environmental impact for weight
(define-read-only (calculate-co2-impact (plastic-type uint) (weight uint))
  (let (
    (co2-factor (if (is-eq plastic-type plastic-type-pet) u1800 u1500))
    (co2-saved-grams (/ (* weight co2-factor) u1000))
  )
    (ok co2-saved-grams)
  )
)
