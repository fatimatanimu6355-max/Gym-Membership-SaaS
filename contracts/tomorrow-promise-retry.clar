;; tomorrow-promise-retry
;; Manages recurring workout commitments and rescheduling
;; Tracks promises, fulfillment, retry logic, and motivation streaks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-promise-not-found (err u301))
(define-constant err-promise-already-fulfilled (err u302))
(define-constant err-promise-already-exists (err u303))
(define-constant err-invalid-date (err u304))
(define-constant err-max-reschedules (err u305))
(define-constant err-not-promise-owner (err u306))
(define-constant err-promise-expired (err u307))

;; Maximum reschedules allowed per promise
(define-constant max-reschedules u5)

;; Grace period for fulfillment (in blocks, ~1 day = 144 blocks)
(define-constant grace-period u144)

;; Streak milestone thresholds
(define-constant bronze-streak u5)
(define-constant silver-streak u10)
(define-constant gold-streak u20)
(define-constant platinum-streak u50)

;; Data Variables
(define-data-var total-promises uint u0)
(define-data-var total-fulfilled uint u0)
(define-data-var total-broken uint u0)
(define-data-var promise-id-nonce uint u0)

;; Promise data structure
(define-map promises
  uint ;; promise-id
  {
    owner: principal,
    promised-date: uint,
    created-at: uint,
    fulfilled: bool,
    fulfilled-at: uint,
    reschedule-count: uint,
    status: (string-ascii 20),
    workout-type: (string-ascii 50),
    original-date: uint
  }
)

;; User promise tracking
(define-map user-promises
  principal
  {
    total-promises: uint,
    fulfilled-promises: uint,
    broken-promises: uint,
    current-streak: uint,
    longest-streak: uint,
    last-fulfillment: uint,
    active-promises: uint
  }
)

;; Promise reschedule history
(define-map reschedule-history
  { promise-id: uint, reschedule-num: uint }
  { old-date: uint, new-date: uint, timestamp: uint }
)

;; Streak achievements
(define-map achievements
  principal
  {
    bronze: bool,
    silver: bool,
    gold: bool,
    platinum: bool,
    total-points: uint
  }
)

;; Private Functions

(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-promise-owner (promise-id uint) (user principal))
  (match (map-get? promises promise-id)
    promise (is-eq (get owner promise) user)
    false
  )
)

(define-private (update-streak (user principal) (fulfilled bool))
  (let
    (
      (user-data (default-to
        {
          total-promises: u0,
          fulfilled-promises: u0,
          broken-promises: u0,
          current-streak: u0,
          longest-streak: u0,
          last-fulfillment: u0,
          active-promises: u0
        }
        (map-get? user-promises user)
      ))
      (current-streak (get current-streak user-data))
      (longest-streak (get longest-streak user-data))
    )
    (if fulfilled
      (let
        (
          (new-streak (+ current-streak u1))
          (new-longest (if (> new-streak longest-streak) new-streak longest-streak))
        )
        (map-set user-promises user
          (merge user-data {
            current-streak: new-streak,
            longest-streak: new-longest,
            last-fulfillment: stacks-block-height
          })
        )
        (check-achievements user new-streak)
      )
      (map-set user-promises user
        (merge user-data { current-streak: u0 })
      )
    )
  )
)

(define-private (check-achievements (user principal) (streak uint))
  (let
    (
      (current-achievements (default-to
        { bronze: false, silver: false, gold: false, platinum: false, total-points: u0 }
        (map-get? achievements user)
      ))
    )
    (map-set achievements user {
      bronze: (or (get bronze current-achievements) (>= streak bronze-streak)),
      silver: (or (get silver current-achievements) (>= streak silver-streak)),
      gold: (or (get gold current-achievements) (>= streak gold-streak)),
      platinum: (or (get platinum current-achievements) (>= streak platinum-streak)),
      total-points: (+ (get total-points current-achievements) u10)
    })
  )
)

;; Public Functions

;; Create a new workout promise
(define-public (create-promise (promised-date uint) (workout-type (string-ascii 50)))
  (let
    (
      (new-promise-id (+ (var-get promise-id-nonce) u1))
      (user-data (default-to
        {
          total-promises: u0,
          fulfilled-promises: u0,
          broken-promises: u0,
          current-streak: u0,
          longest-streak: u0,
          last-fulfillment: u0,
          active-promises: u0
        }
        (map-get? user-promises tx-sender)
      ))
    )
    (asserts! (> promised-date stacks-block-height) err-invalid-date)
    
    (map-set promises new-promise-id {
      owner: tx-sender,
      promised-date: promised-date,
      created-at: stacks-block-height,
      fulfilled: false,
      fulfilled-at: u0,
      reschedule-count: u0,
      status: "pending",
      workout-type: workout-type,
      original-date: promised-date
    })
    
    (map-set user-promises tx-sender
      (merge user-data {
        total-promises: (+ (get total-promises user-data) u1),
        active-promises: (+ (get active-promises user-data) u1)
      })
    )
    
    (var-set promise-id-nonce new-promise-id)
    (var-set total-promises (+ (var-get total-promises) u1))
    (ok new-promise-id)
  )
)

;; Fulfill a promise
(define-public (fulfill-promise (promise-id uint))
  (let
    (
      (promise (unwrap! (map-get? promises promise-id) err-promise-not-found))
      (user-data (unwrap! (map-get? user-promises tx-sender) err-promise-not-found))
    )
    (asserts! (is-promise-owner promise-id tx-sender) err-not-promise-owner)
    (asserts! (not (get fulfilled promise)) err-promise-already-fulfilled)
    (asserts! (<= stacks-block-height (+ (get promised-date promise) grace-period)) err-promise-expired)
    
    (map-set promises promise-id
      (merge promise {
        fulfilled: true,
        fulfilled-at: stacks-block-height,
        status: "fulfilled"
      })
    )
    
    (map-set user-promises tx-sender
      (merge user-data {
        fulfilled-promises: (+ (get fulfilled-promises user-data) u1),
        active-promises: (- (get active-promises user-data) u1)
      })
    )
    
    (var-set total-fulfilled (+ (var-get total-fulfilled) u1))
    (update-streak tx-sender true)
    (ok true)
  )
)

;; Reschedule a promise
(define-public (reschedule-promise (promise-id uint) (new-date uint))
  (let
    (
      (promise (unwrap! (map-get? promises promise-id) err-promise-not-found))
      (reschedule-num (get reschedule-count promise))
    )
    (asserts! (is-promise-owner promise-id tx-sender) err-not-promise-owner)
    (asserts! (not (get fulfilled promise)) err-promise-already-fulfilled)
    (asserts! (< reschedule-num max-reschedules) err-max-reschedules)
    (asserts! (> new-date stacks-block-height) err-invalid-date)
    
    ;; Record reschedule history
    (map-set reschedule-history
      { promise-id: promise-id, reschedule-num: (+ reschedule-num u1) }
      {
        old-date: (get promised-date promise),
        new-date: new-date,
        timestamp: stacks-block-height
      }
    )
    
    (map-set promises promise-id
      (merge promise {
        promised-date: new-date,
        reschedule-count: (+ reschedule-num u1),
        status: "rescheduled"
      })
    )
    
    (ok true)
  )
)

;; Mark promise as broken
(define-public (mark-broken (promise-id uint))
  (let
    (
      (promise (unwrap! (map-get? promises promise-id) err-promise-not-found))
      (user-data (unwrap! (map-get? user-promises tx-sender) err-promise-not-found))
    )
    (asserts! (is-promise-owner promise-id tx-sender) err-not-promise-owner)
    (asserts! (not (get fulfilled promise)) err-promise-already-fulfilled)
    
    (map-set promises promise-id
      (merge promise { status: "broken" })
    )
    
    (map-set user-promises tx-sender
      (merge user-data {
        broken-promises: (+ (get broken-promises user-data) u1),
        active-promises: (- (get active-promises user-data) u1)
      })
    )
    
    (var-set total-broken (+ (var-get total-broken) u1))
    (update-streak tx-sender false)
    (ok true)
  )
)

;; Cancel a promise
(define-public (cancel-promise (promise-id uint))
  (let
    (
      (promise (unwrap! (map-get? promises promise-id) err-promise-not-found))
      (user-data (unwrap! (map-get? user-promises tx-sender) err-promise-not-found))
    )
    (asserts! (is-promise-owner promise-id tx-sender) err-not-promise-owner)
    (asserts! (not (get fulfilled promise)) err-promise-already-fulfilled)
    
    (map-set promises promise-id
      (merge promise { status: "cancelled" })
    )
    
    (map-set user-promises tx-sender
      (merge user-data {
        active-promises: (- (get active-promises user-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-promise (promise-id uint))
  (map-get? promises promise-id)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-promises user)
)

(define-read-only (get-user-achievements (user principal))
  (map-get? achievements user)
)

(define-read-only (get-reschedule-history (promise-id uint) (reschedule-num uint))
  (map-get? reschedule-history { promise-id: promise-id, reschedule-num: reschedule-num })
)

(define-read-only (get-total-promises)
  (var-get total-promises)
)

(define-read-only (get-total-fulfilled)
  (var-get total-fulfilled)
)

(define-read-only (get-total-broken)
  (var-get total-broken)
)

(define-read-only (get-fulfillment-rate (user principal))
  (match (map-get? user-promises user)
    data
      (let
        (
          (total (get total-promises data))
          (fulfilled (get fulfilled-promises data))
        )
        (if (> total u0)
          (ok (/ (* fulfilled u100) total))
          (ok u0)
        )
      )
    (ok u0)
  )
)

(define-read-only (is-promise-overdue (promise-id uint))
  (match (map-get? promises promise-id)
    promise
      (ok (and
        (not (get fulfilled promise))
        (> stacks-block-height (+ (get promised-date promise) grace-period))
      ))
    err-promise-not-found
  )
)

(define-read-only (get-current-streak (user principal))
  (match (map-get? user-promises user)
    data (ok (get current-streak data))
    (ok u0)
  )
)

