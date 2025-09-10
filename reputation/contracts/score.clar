;; Reputation Score Contract
;; A robust system for managing user reputation scores with decay and governance

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_SCORE (err u101))
(define-constant ERR_USER_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INVALID_DECAY (err u104))
(define-constant ERR_INVALID_INPUT (err u105))
(define-constant MIN_SCORE u0)
(define-constant MAX_SCORE u1000)
(define-constant DEFAULT_DECAY_RATE u5) ;; 5% decay per period
(define-constant DECAY_PERIOD u144) ;; ~1 day in blocks (assuming 10min blocks)

;; Data Variables
(define-data-var contract-owner principal CONTRACT_OWNER)
(define-data-var total-users uint u0)
(define-data-var decay-enabled bool true)
(define-data-var global-decay-rate uint DEFAULT_DECAY_RATE)

;; Data Maps
(define-map user-reputation
  { user: principal }
  {
    score: uint,
    last-updated: uint,
    total-interactions: uint,
    positive-feedback: uint,
    negative-feedback: uint
  }
)

(define-map authorized-updaters principal bool)
(define-map user-history
  { user: principal, block: uint }
  { score: uint, action: (string-ascii 50) }
)

;; Private Functions
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

(define-private (is-authorized-updater)
  (or (is-contract-owner)
      (default-to false (map-get? authorized-updaters tx-sender))
  )
)

(define-private (validate-principal (user principal))
  (not (is-eq user 'SP000000000000000000002Q6VF78))
)

(define-private (validate-action (action (string-ascii 50)))
  (> (len action) u0)
)

(define-private (calculate-decay (current-score uint) (blocks-elapsed uint))
  (let (
    (decay-periods (/ blocks-elapsed DECAY_PERIOD))
    (decay-amount (/ (* current-score (var-get global-decay-rate) decay-periods) u100))
  )
    (if (>= decay-amount current-score)
        MIN_SCORE
        (- current-score decay-amount)
    )
  )
)

(define-private (apply-score-decay (user principal))
  (let (
    (user-data (unwrap! (map-get? user-reputation { user: user }) (err ERR_USER_NOT_FOUND)))
    (current-block block-height)
    (blocks-elapsed (- current-block (get last-updated user-data)))
  )
    (if (and (var-get decay-enabled) (> blocks-elapsed DECAY_PERIOD))
        (let (
          (decayed-score (calculate-decay (get score user-data) blocks-elapsed))
        )
          (map-set user-reputation
            { user: user }
            (merge user-data { 
              score: decayed-score,
              last-updated: current-block 
            })
          )
          (ok decayed-score)
        )
        (ok (get score user-data))
    )
  )
)

(define-private (validate-score (score uint))
  (and (>= score MIN_SCORE) (<= score MAX_SCORE))
)

(define-private (safe-initialize-user (validated-user principal) (validated-score uint))
  (begin
    (map-set user-reputation
      { user: validated-user }
      {
        score: validated-score,
        last-updated: block-height,
        total-interactions: u0,
        positive-feedback: u0,
        negative-feedback: u0
      }
    )
    
    (var-set total-users (+ (var-get total-users) u1))
    
    (map-set user-history
      { user: validated-user, block: block-height }
      { score: validated-score, action: "initialized" }
    )
    validated-score
  )
)

;; Public Functions

;; Initialize user reputation
(define-public (initialize-user (user principal) (initial-score uint))
  (begin
    (asserts! (is-authorized-updater) ERR_UNAUTHORIZED)
    (asserts! (validate-principal user) ERR_INVALID_INPUT)
    (asserts! (validate-score initial-score) ERR_INVALID_SCORE)
    (asserts! (is-none (map-get? user-reputation { user: user })) ERR_ALREADY_EXISTS)
    
    (ok (safe-initialize-user user initial-score))
  )
)

;; Update reputation score
(define-public (update-reputation (user principal) (score-change int) (action (string-ascii 50)))
  (begin
    (asserts! (is-authorized-updater) ERR_UNAUTHORIZED)
    (asserts! (validate-principal user) ERR_INVALID_INPUT)
    (asserts! (validate-action action) ERR_INVALID_INPUT)
    
    (let (
      (current-score (unwrap! (apply-score-decay user) ERR_USER_NOT_FOUND))
      (user-data (unwrap! (map-get? user-reputation { user: user }) ERR_USER_NOT_FOUND))
      (new-score-int (+ (to-int current-score) score-change))
      (new-score (if (< new-score-int (to-int MIN_SCORE))
                    MIN_SCORE
                    (if (> new-score-int (to-int MAX_SCORE))
                        MAX_SCORE
                        (to-uint new-score-int)
                    )
                 ))
    )
      
      (map-set user-reputation
        { user: user }
        (merge user-data {
          score: new-score,
          last-updated: block-height,
          total-interactions: (+ (get total-interactions user-data) u1),
          positive-feedback: (if (> score-change 0)
                              (+ (get positive-feedback user-data) u1)
                              (get positive-feedback user-data)),
          negative-feedback: (if (< score-change 0)
                              (+ (get negative-feedback user-data) u1)
                              (get negative-feedback user-data))
        })
      )
      
      (map-set user-history
        { user: user, block: block-height }
        { score: new-score, action: action }
      )
      
      (ok new-score)
    )
  )
)

;; Batch reputation update
(define-public (batch-update-reputation (updates (list 10 { user: principal, change: int, action: (string-ascii 50) })))
  (begin
    (asserts! (is-authorized-updater) ERR_UNAUTHORIZED)
    (ok (map update-single-reputation updates))
  )
)

(define-private (update-single-reputation (update { user: principal, change: int, action: (string-ascii 50) }))
  (let (
    (validated-user (get user update))
    (validated-change (get change update))
    (validated-action (get action update))
  )
    (if (and (validate-principal validated-user) (validate-action validated-action))
        (update-reputation validated-user validated-change validated-action)
        ERR_INVALID_INPUT
    )
  )
)

;; Administrative Functions

;; Add authorized updater
(define-public (add-authorized-updater (updater principal))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (validate-principal updater) ERR_INVALID_INPUT)
    (map-set authorized-updaters updater true)
    (ok true)
  )
)

;; Remove authorized updater
(define-public (remove-authorized-updater (updater principal))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (validate-principal updater) ERR_INVALID_INPUT)
    (map-delete authorized-updaters updater)
    (ok true)
  )
)

;; Set decay parameters
(define-public (set-decay-parameters (enabled bool) (rate uint))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (<= rate u100) ERR_INVALID_DECAY)
    (var-set decay-enabled enabled)
    (var-set global-decay-rate rate)
    (ok true)
  )
)

;; Transfer ownership
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (validate-principal new-owner) ERR_INVALID_INPUT)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Read-only Functions

;; Get user reputation with decay applied
(define-read-only (get-reputation (user principal))
  (if (validate-principal user)
      (match (map-get? user-reputation { user: user })
        user-data (let (
          (current-score (get score user-data))
          (blocks-elapsed (- block-height (get last-updated user-data)))
        )
          (if (and (var-get decay-enabled) (> blocks-elapsed DECAY_PERIOD))
              (ok (calculate-decay current-score blocks-elapsed))
              (ok current-score)
          )
        )
        ERR_USER_NOT_FOUND
      )
      ERR_INVALID_INPUT
  )
)

;; Get user full data
(define-read-only (get-user-data (user principal))
  (if (validate-principal user)
      (ok (map-get? user-reputation { user: user }))
      ERR_INVALID_INPUT
  )
)

;; Get user history
(define-read-only (get-user-history (user principal) (block uint))
  (if (validate-principal user)
      (ok (map-get? user-history { user: user, block: block }))
      ERR_INVALID_INPUT
  )
)

;; Check if user exists
(define-read-only (user-exists (user principal))
  (if (validate-principal user)
      (is-some (map-get? user-reputation { user: user }))
      false
  )
)

;; Get contract stats
(define-read-only (get-contract-stats)
  {
    total-users: (var-get total-users),
    decay-enabled: (var-get decay-enabled),
    decay-rate: (var-get global-decay-rate),
    current-block: block-height
  }
)

;; Check authorization
(define-read-only (is-authorized (user principal))
  (if (validate-principal user)
      (or (is-eq user (var-get contract-owner))
          (default-to false (map-get? authorized-updaters user))
      )
      false
  )
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)